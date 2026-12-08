use "pony_test"
use fixer = ".."

actor \nodoc\ Main is TestList
  new create(env: Env) => PonyTest(env, this)

  fun tag tests(test: PonyTest) =>
    test(_TestDiagnostics)
    test(_TestFixes)

class \nodoc\ iso _TestDiagnostics is UnitTest
  fun name(): String => "pony-lint-fixer/diagnostics"

  fun apply(h: TestHelper) =>
    let parsed = fixer.ParseLintDiagnostics(
      "irc/message.pony:24:3: error[style/docstring-format]: opening docstring\n" +
      "not a diagnostic\n" +
      "irc/config.pony:2:1: error[safety/exhaustive-match]: add annotation\n")
    h.assert_eq[USize](parsed.size(), 2)
    try
      h.assert_eq[String](parsed(0)?.path, "irc/message.pony")
      h.assert_eq[USize](parsed(0)?.line, 24)
      h.assert_eq[USize](parsed(0)?.column, 3)
      h.assert_eq[String](parsed(0)?.rule, "style/docstring-format")
      h.assert_eq[String](parsed(1)?.path, "irc/config.pony")
    else
      h.fail("missing parsed diagnostics")
    end

class \nodoc\ iso _TestFixes is UnitTest
  fun name(): String => "pony-lint-fixer/source-fixes"

  fun apply(h: TestHelper) =>
    _expect_fix(h, "style/docstring-format", "  \"\"\"A parsed message.\"\"\"",
      "  \"\"\"\n  A parsed message.\n  \"\"\"")
    _expect_fix(h, "safety/exhaustive-match", "    match kind",
      "    match \\exhaustive\\ kind")
    _expect_fix(h, "style/assignment-indent", "    let value = compute()",
      "    let value =\n      compute()")
    _expect_fix(h, "style/match-no-single-line",
      "    match timer | let timer: Timer => cancel(timer) end",
      "    match timer\n    | let timer: Timer => cancel(timer)\n    end")
    _expect_fix(h, "style/trailing-whitespace", "let x = 1  \t", "let x = 1")
    _expect_fix(h, "style/comment-spacing", "//  Comment", "// Comment")
    _expect_fix(h, "style/partial-call-spacing", "let x = foo() ?", "let x = foo()?")
    _expect_fix(h, "style/partial-spacing", "fun bar()? => None", "fun bar() ? => None")
    _expect_fix(h, "style/testlist-nodoc", "actor Main is TestList",
      "actor \\nodoc\\ Main is TestList")
    h.assert_true(
      fixer.PonyLintFixer.fix_line("style/line-length", "let x = 1") is None)

    let lines = ["let valid ="; "  is IRCConfig"]
    h.assert_true(fixer.PonyLintFixer.fix_operator_spacing(lines, 1))
    try
      h.assert_eq[String](lines(0)?, "let valid = is")
      h.assert_eq[String](lines(1)?, "  IRCConfig")
    else
      h.fail("operator-spacing changed the line count")
    end

    let blanks = ["\"\"\""; ""; "text"]
    h.assert_true(fixer.PonyLintFixer.apply(blanks,
      fixer.LintDiagnostic("sample.pony", 2, 1, "style/docstring-leading-blank", "")))
    h.assert_eq[USize](blanks.size(), 2)

    let match_lines = ["  match value"; "    | A => None"; "  end"]
    h.assert_true(fixer.PonyLintFixer.apply(match_lines,
      fixer.LintDiagnostic("sample.pony", 2, 5, "style/match-case-indent", "")))
    try
      h.assert_eq[String](match_lines(1)?, "  | A => None")
    else
      h.fail("match case alignment failed")
    end

  fun _expect_fix(h: TestHelper, rule: String val, line: String val,
    expected: String val)
  =>
    match fixer.PonyLintFixer.fix_line(rule, line)
    | let actual: String val => h.assert_eq[String](actual, expected)
    else h.fail("no fix produced for " + rule)
    end
