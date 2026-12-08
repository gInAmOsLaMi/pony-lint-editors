use "backpressure"
use "files"
use "json"
use "pony_test"
use "process"

actor \nodoc\ Main is TestList
  new create(env: Env) => PonyTest(env, this)

  fun tag tests(test: PonyTest) =>
    test(_TestMCPExchange)

class \nodoc\ iso _TestMCPExchange is UnitTest
  fun name(): String => "pony-lint-mcp/stdio-exchange"

  fun apply(h: TestHelper) =>
    let auth = FileAuth(h.env.root)
    let fixture = FilePath(auth,
      "pony-lint-editors/test_fixture/irc_client_error_string.pony")
    let file = File.create(fixture)
    file.set_length(0)
    file.write(
      "primitive One\n" +
      "primitive Two\n" +
      "type Reason is (One | Two)\n\n" +
      "primitive IRCClientErrorString\n" +
      "  \"\"\"Returns an error description.\"\"\"\n\n" +
      "  fun apply(reason: Reason): String =>\n" +
      "    match reason\n" +
      "    | One => \"first\"\n" +
      "    | Two => \"second\"\n" +
      "    end\n")
    file.dispose()

    let client = _MCPIntegration(h, fixture)
    let path = FilePath(auth, "pony-lint-editors/build/pony_lint_mcp")
    let args = recover val ["pony_lint_mcp"] end
    match \exhaustive\ StartProcess(StartProcessAuth(h.env.root),
      ApplyReleaseBackpressureAuth(h.env.root),
      recover _MCPTestProcessNotify(client) end, path, args, h.env.vars)
    | let process: ProcessMonitor =>
      client.start(process)
      h.dispose_when_done(process)
    | let failure: ProcessError =>
      h.fail("unable to start MCP server: " + failure.string())
    end
    h.long_test(30_000_000_000)

actor _MCPIntegration
  let _h: TestHelper
  let _fixture: FilePath
  var _process: (ProcessMonitor | None) = None
  var _buffer: String iso = recover iso String end
  var _step: USize = 1

  new create(h: TestHelper, fixture: FilePath) =>
    _h = h
    _fixture = fixture

  be start(process: ProcessMonitor) =>
    _process = process
    _send("{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\"," +
      "\"params\":{\"protocolVersion\":\"2025-06-18\",\"capabilities\":{}}}")

  be stdout(data: Array[U8] iso) =>
    _buffer.append(String.from_iso_array(consume data))
    while true do
      try
        let newline = _buffer.find("\n")?
        let line = _buffer.substring(0, newline.isize())
        _buffer.delete(0, newline.usize() + 1)
        try
          _handle(consume line)?
        else
          _fail("invalid MCP response")
        end
      else
        break
      end
    end

  be failed(message: String val) =>
    _fail(message)

  be exited(status: ProcessExitStatus) =>
    if status.string() == "Exited(0)" then
      _h.complete(true)
    else
      _h.fail("MCP exit status: " + status.string())
    end

  fun ref _handle(line: String val) ? =>
    match \exhaustive\ JSONParser.parse(line)
    | let response: JSONValue =>
      let result = JSONNav(response)("result")
      match _step
      | 1 =>
        if result("protocolVersion").as_string()? != "2025-06-18" then
          _fail("unexpected protocol version")
          return
        end
        _step = 2
        _send("{\"jsonrpc\":\"2.0\",\"method\":\"notifications/initialized\"}")
        _send("{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/list\"}")
      | 2 =>
        if result("tools").as_array()?.size() != 2 then
          _fail("expected lint and fix tools")
          return
        end
        _step = 3
        _send("{\"jsonrpc\":\"2.0\",\"id\":3,\"method\":\"tools/call\"," +
          "\"params\":{\"name\":\"lint\",\"arguments\":{\"paths\":" +
          "[\"pony-lint-editors/test_fixture\"],\"corral\":false}}}")
      | 3 =>
        if not result("content")(0)("text").as_string()?
          .contains("style/docstring-format")
        then
          _fail("lint did not return the fixture diagnostic")
          return
        end
        _step = 4
        _send("{\"jsonrpc\":\"2.0\",\"id\":4,\"method\":\"tools/call\"," +
          "\"params\":{\"name\":\"fix\",\"arguments\":{\"paths\":" +
          "[\"pony-lint-editors/test_fixture\"],\"corral\":false}}}")
      | 4 =>
        if not result("content")(0)("text").as_string()?
          .contains("Applied 2 supported fixes")
        then
          _fail("fix did not apply two changes")
          return
        end
        let file = File.open(_fixture)
        let content = file.read_string(file.size())
        file.dispose()
        if not content.contains("match \\exhaustive\\ reason") then
          _fail("fixture lacks exhaustive annotation")
          return
        end
        _step = 5
        _send("{\"jsonrpc\":\"2.0\",\"id\":5,\"method\":\"shutdown\"}")
      | 5 =>
        _step = 6
        _send("{\"jsonrpc\":\"2.0\",\"method\":\"exit\"}")
        match _process
        | let process: ProcessMonitor => process.done_writing()
        end
      end
    | let failure: JSONParseError =>
      _fail(failure.message)
    end

  fun ref _send(line: String val) =>
    match _process
    | let process: ProcessMonitor => process.print(line)
    end

  fun ref _fail(message: String val) =>
    _h.fail(message)
    match _process
    | let process: ProcessMonitor => process.dispose()
    end
    _h.complete(false)

class _MCPTestProcessNotify is ProcessNotify
  let _client: _MCPIntegration

  new create(client: _MCPIntegration) =>
    _client = client

  fun ref stdout(process: ProcessMonitor ref, data: Array[U8] iso) =>
    _client.stdout(consume data)

  fun ref stderr(process: ProcessMonitor ref, data: Array[U8] iso) =>
    None

  fun ref failed(process: ProcessMonitor ref, err: ProcessError) =>
    _client.failed(err.string())

  fun ref dispose(process: ProcessMonitor ref,
    child_exit_status: ProcessExitStatus)
  =>
    _client.exited(child_exit_status)
