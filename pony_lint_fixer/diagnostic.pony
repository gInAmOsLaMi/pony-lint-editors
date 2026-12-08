class val LintDiagnostic
  """One file location and rule from a pony-lint diagnostic."""

  let path: String val
  let line: USize
  let column: USize
  let rule: String val
  let message: String val

  new val create(path': String val, line': USize, column': USize,
    rule': String val, message': String val)
  =>
    path = path'
    line = line'
    column = column'
    rule = rule'
    message = message'

primitive ParseLintDiagnostics
  """Parses pony-lint's text diagnostics without evaluating source code."""

  fun apply(report: String val): Array[LintDiagnostic val] val =>
    """Returns valid diagnostics in report order and ignores other output."""
    let diagnostics = recover iso Array[LintDiagnostic val] end
    for line in report.split("\n").values() do
      try
        let marker = line.find(": error[")?.usize()
        let location = line.substring(0, marker.isize())
        let details = line.substring((marker + 8).isize())
        let close = details.find("]:")?.usize()
        let rule = details.substring(0, close.isize())
        let message = details.substring((close + 3).isize())
        let parts = location.split(":")
        if parts.size() != 3 then continue end
        let line_number = parts(1)?.usize()?
        let column = parts(2)?.usize()?
        if (line_number == 0) or (column == 0) then continue end
        diagnostics.push(LintDiagnostic(parts(0)?, line_number, column,
          consume rule, consume message))
      end
    end
    consume diagnostics
