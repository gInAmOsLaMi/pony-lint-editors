use "backpressure"
use "files"
use "process"

actor Main
  new create(env: Env) =>
    let argv0 = try env.args(0)? else "" end
    let paths = recover iso Array[String val] end
    var corral = false
    for arg in env.args.values() do
      if arg == "--corral" then
        corral = true
      elseif arg.at("-", 0) then
        if arg != argv0 then
          env.err.print("Usage: pony_lint_fixer [--corral] <path>...")
          env.exitcode(2)
          return
        end
      elseif arg != argv0 then
        paths.push(arg.clone())
      end
    end
    if paths.size() == 0 then paths.push(".".clone()) end
    _LintRunner(env, consume paths, corral)

actor _LintRunner
  let _env: Env
  let _paths: Array[String val] val
  let _corral: Bool
  embed _engine: LintFixEngine
  var _report: String iso = recover iso String end
  var _monitor: (ProcessMonitor | None) = None
  var _round: USize = 0
  var _fixed: USize = 0
  var _finished: Bool = false

  new create(env: Env, paths: Array[String val] val, corral: Bool) =>
    _env = env
    _paths = paths
    _corral = corral
    _engine = LintFixEngine(env)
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
    let path = FilePath(FileAuth(_env.root), "/usr/bin/env")
    match StartProcess(StartProcessAuth(_env.root),
      ApplyReleaseBackpressureAuth(_env.root),
      recover _LintProcessNotify(this) end, path, consume args, _env.vars)
    | let monitor: ProcessMonitor =>
      _monitor = monitor
    | let failure: ProcessError =>
      _env.err.print("Unable to run pony-lint: " + failure.string())
      _env.exitcode(1)
      _finished = true
    end

  be _append(data: Array[U8] iso) =>
    if _finished then return end
    if (_report.size() + data.size()) > 67_108_864 then
      _failed("pony-lint output exceeds the 64 MiB limit")
      return
    end
    _report.append(String.from_iso_array(consume data))

  be _failed(message: String val) =>
    if _finished then return end
    _finished = true
    match _monitor
    | let monitor: ProcessMonitor => monitor.dispose()
    end
    _env.err.print("pony-lint failed: " + message)
    _env.exitcode(1)

  be _complete() =>
    if _finished then return end
    _monitor = None
    let report: String val = _report = recover iso String end
    let fixed = _engine.apply(report)
    _fixed = _fixed + fixed
    if (fixed > 0) and (_round < 8) then
      _round = _round + 1
      _start()
      return
    end
    _finished = true
    _env.out.print("Applied " + _fixed.string() + " supported fixes")
    if report.size() > 0 then _env.out.write(report) end

class _LintProcessNotify is ProcessNotify
  let _runner: _LintRunner

  new create(runner: _LintRunner) =>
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
