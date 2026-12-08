"""
# Pony Lint MCP

A Model Context Protocol server that exposes `lint` and `fix` tools over stdio.
The server reads one JSON-RPC message per line and writes only JSON-RPC messages
to stdout. It uses the same fix engine as `pony_lint_fixer`.
"""

use "backpressure"
use "files"
use "json"
use "process"
use fixer = "../pony_lint_fixer"

actor _MCPServer
  let _env: Env
  let _input_buffer: String ref = String
  var _input: (InputStream | None) = None
  var _busy: Bool = false
  var _runner: (_MCPToolRunner | None) = None

  new create(env: Env) =>
    _env = env
    _input = _env.input(
      object iso is InputNotify
        let server: _MCPServer tag = this

        fun ref apply(data: Array[U8] iso) =>
          server._receive(consume data)

        fun ref dispose() =>
          server._shutdown()
      end,
      512)

  be _receive(data: Array[U8] iso) =>
    if (_input_buffer.size() + data.size()) > 16_777_216 then
      _input_buffer.clear()
      _error("", -32700, "MCP input exceeds the 16 MiB limit")
      return
    end
    _input_buffer.append(consume data)
    while true do
      try
        let newline = _input_buffer.find("\n")?
        let line = _input_buffer.substring(0, newline.isize())
        _input_buffer.delete(0, newline.usize() + 1)
        let trimmed = line.clone()
        trimmed.strip()
        if trimmed.size() > 0 then _handle(consume trimmed) end
      else
        break
      end
    end

  fun ref _handle(line: String val) =>
    match \exhaustive\ JSONParser.parse(line)
    | let request: JSONValue =>
      let nav = JSONNav(request)
      let id = _id(nav)
      let method_nav = nav("method")
      if not method_nav.found() then return end
      try
        let method = method_nav.as_string()?
        match method
        | "initialize" => _initialize(id)
        | "notifications/initialized" => None
        | "notifications/cancelled" => None
        | "ping" => _result(id, JSONObject)
        | "tools/list" => _result(id, JSONObject.update("tools", _tool_list()))
        | "tools/call" => _tool_call(id, nav)
        | "shutdown" => _result(id, None)
        | "exit" => _shutdown()
        else
          _error(id, -32601, "Method not found: " + method)
        end
      else
        _error(id, -32602, "method must be a string")
      end
    | let failure: JSONParseError =>
      _error("", -32700, failure.message)
    end

  fun _id(nav: JSONNav): JSONValue =>
    let id_nav = nav("id")
    if not id_nav.found() then return "" end
    try
      id_nav.as_i64()?
    else
      try id_nav.as_string()? else "" end
    end

  fun _initialize(id: JSONValue) =>
    let result = JSONObject
      .update("protocolVersion", "2025-06-18")
      .update("capabilities", JSONObject.update("tools",
        JSONObject.update("listChanged", false)))
      .update("serverInfo", JSONObject
        .update("name", "pony-lint-fixer")
        .update("version", "0.1.0"))
      .update("instructions",
        "Use lint to inspect Pony sources without changes. Use fix only when " +
        "supported conservative fixes should be written to the workspace.")
    _result(id, result)

  fun _tool_list(): JSONArray =>
    let schema = JSONObject
      .update("type", "object")
      .update("properties", JSONObject
        .update("paths", JSONObject
          .update("type", "array")
          .update("items", JSONObject.update("type", "string"))
          .update("description", "Files or directories to lint; defaults to the current workspace"))
        .update("corral", JSONObject
          .update("type", "boolean")
          .update("default", true)
          .update("description", "Run pony-lint through Corral")))
    JSONArray
      .push(JSONObject
        .update("name", "lint")
        .update("description", "Run pony-lint without modifying files")
        .update("inputSchema", schema))
      .push(JSONObject
        .update("name", "fix")
        .update("description",
          "Apply supported conservative pony-lint fixes and report remaining diagnostics")
        .update("inputSchema", schema))

  fun ref _tool_call(id: JSONValue, nav: JSONNav) =>
    if _busy then
      _error(id, -32000, "Another pony-lint tool call is still running")
      return
    end
    try
      let name = nav("params")("name").as_string()?
      let fix = match name
        | "lint" => false
        | "fix" => true
        else
          _error(id, -32602, "Unknown tool: " + name)
          return
        end
      let paths = recover iso Array[String val] end
      let arguments = nav("params")("arguments")
      let paths_nav = arguments("paths")
      if paths_nav.found() then
        for value in paths_nav.as_array()?.values() do
          paths.push(JSONNav(value).as_string()?)
        end
      end
      if paths.size() == 0 then paths.push(".".clone()) end
      let corral = if arguments("corral").found() then
        arguments("corral").as_bool()?
      else
        true
      end
      _busy = true
      _runner = _MCPToolRunner(this, id, fix, consume paths, corral, _env)
    else
      _error(id, -32602, "tools/call requires a tool name and valid arguments")
    end

  be _tool_done(id: JSONValue, fix: Bool, report: String val, fixed: USize) =>
    _runner = None
    _busy = false
    let summary = if fix then
      "Applied " + fixed.string() + " supported fixes\n"
    else
      ""
    end
    let content = JSONArray.push(JSONObject
      .update("type", "text")
      .update("text", summary + report))
    _result(id, JSONObject
      .update("content", content)
      .update("isError", false))

  be _tool_failed(id: JSONValue, message: String val) =>
    _runner = None
    _busy = false
    _result(id, JSONObject
      .update("content", JSONArray.push(JSONObject
        .update("type", "text")
        .update("text", message)))
      .update("isError", true))

  be _shutdown() =>
    match _runner
    | let runner: _MCPToolRunner => runner.cancel()
    end
    match _input
    | let subscription: InputStream => subscription.dispose()
    end
    _env.exitcode(0)

  fun _result(id: JSONValue, result: JSONValue) =>
    _env.out.print(JSONObject
      .update("jsonrpc", "2.0")
      .update("id", id)
      .update("result", result)
      .print())

  fun _error(id: JSONValue, code: I64, message: String val) =>
    _env.out.print(JSONObject
      .update("jsonrpc", "2.0")
      .update("id", id)
      .update("error", JSONObject
        .update("code", code)
        .update("message", message))
      .print())

actor _MCPToolRunner
  let _server: _MCPServer
  let _env: Env
  let _id: JSONValue
  let _fix: Bool
  let _paths: Array[String val] val
  let _corral: Bool
  embed _engine: fixer.LintFixEngine
  var _report: String iso = recover iso String end
  var _monitor: (ProcessMonitor | None) = None
  var _round: USize = 0
  var _fixed: USize = 0
  var _finished: Bool = false

  new create(server: _MCPServer, id: JSONValue, fix: Bool,
    paths: Array[String val] val, corral: Bool, env: Env)
  =>
    _server = server
    _env = env
    _id = id
    _fix = fix
    _paths = paths
    _corral = corral
    _engine = fixer.LintFixEngine(env)
    _start()

  fun ref _start() =>
    let program = if _corral then "corral" else "pony-lint" end
    let args = recover iso Array[String val] end
    args.push("env")
    args.push(program)
    if _corral then
      args.push("run")
      args.push("--")
      args.push("pony-lint")
    end
    args.append(_paths)
    match StartProcess(StartProcessAuth(_env.root),
      ApplyReleaseBackpressureAuth(_env.root),
      recover _MCPProcessNotify(this) end,
      FilePath(FileAuth(_env.root), "/usr/bin/env"),
      consume args, _env.vars)
    | let monitor: ProcessMonitor => _monitor = monitor
    | let failure: ProcessError =>
      _finished = true
      _server._tool_failed(_id, failure.string())
    end

  be _append(data: Array[U8] iso) =>
    if _finished then return end
    if (_report.size() + data.size()) > 67_108_864 then
      _failed("pony-lint output exceeds the 64 MiB limit")
      return
    end
    _report.append(String.from_iso_array(consume data))

  be cancel() =>
    if _finished then return end
    _finished = true
    match _monitor
    | let monitor: ProcessMonitor => monitor.dispose()
    end

  be _failed(message: String val) =>
    if _finished then return end
    _finished = true
    match _monitor
    | let monitor: ProcessMonitor => monitor.dispose()
    end
    _server._tool_failed(_id, message)

  be _complete() =>
    if _finished then return end
    _monitor = None
    let report: String val = _report = recover iso String end
    let fixed = if _fix then _engine.apply(report) else 0 end
    _fixed = _fixed + fixed
    if _fix and (fixed > 0) and (_round < 8) then
      _round = _round + 1
      _start()
      return
    end
    _finished = true
    _server._tool_done(_id, _fix, report, _fixed)

class _MCPProcessNotify is ProcessNotify
  let _runner: _MCPToolRunner

  new create(runner: _MCPToolRunner) =>
    _runner = runner

  fun ref stdout(process: ProcessMonitor ref, data: Array[U8] iso) =>
    _runner._append(consume data)

  fun ref stderr(process: ProcessMonitor ref, data: Array[U8] iso) =>
    _runner._append(consume data)

  fun ref failed(process: ProcessMonitor ref, err: ProcessError) =>
    _runner._failed(err.string())

  fun ref dispose(process: ProcessMonitor ref,
    child_exit_status: ProcessExitStatus)
  =>
    _runner._complete()
