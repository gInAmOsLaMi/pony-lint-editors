use "collections"
use "files"

class ref LintFixEngine
  """Applies parsed pony-lint diagnostics to files below a process authority root."""

  let _env: Env

  new create(env: Env) =>
    _env = env

  fun ref apply(report: String val): USize =>
    """Applies all supported diagnostics in `report` and returns the change count."""
    let grouped = Map[String val, Array[LintDiagnostic val]]
    for diagnostic in ParseLintDiagnostics(report).values() do
      try
        grouped(diagnostic.path)?.push(diagnostic)
      else
        let diagnostics = Array[LintDiagnostic val]
        diagnostics.push(diagnostic)
        grouped(diagnostic.path) = diagnostics
      end
    end

    var fixed: USize = 0
    for (path, diagnostics) in grouped.pairs() do
      fixed = fixed + _apply_file(path, diagnostics)
    end
    fixed

  fun ref _apply_file(path: String val,
    diagnostics: Array[LintDiagnostic val]): USize
  =>
    let file = File.open(FilePath(FileAuth(_env.root), path))
    if not file.valid() then
      _env.err.print("Unable to read " + path)
      file.dispose()
      return 0
    end
    if file.size() > 67_108_864 then
      _env.err.print("Source file exceeds the 64 MiB limit: " + path)
      file.dispose()
      return 0
    end
    let content = file.read_string(file.size())
    file.dispose()
    let lines = Array[String]
    for line in content.split("\n").values() do
      lines.push(line.clone())
    end

    var fixed: USize = 0
    var index = diagnostics.size()
    while index > 0 do
      index = index - 1
      try
        if PonyLintFixer.apply(lines, diagnostics(index)?) then
          fixed = fixed + 1
        end
      end
    end
    if fixed == 0 then return 0 end

    let output = recover iso String end
    for (line_index, line) in lines.pairs() do
      if line_index > 0 then output.push('\n') end
      output.append(line)
    end
    let destination = File.create(FilePath(FileAuth(_env.root), path))
    if not destination.valid() then
      _env.err.print("Unable to write " + path)
      destination.dispose()
      return 0
    end
    if not destination.set_length(0) then
      _env.err.print("Unable to truncate " + path)
      destination.dispose()
      return 0
    end
    destination.write(consume output)
    destination.dispose()
    fixed
