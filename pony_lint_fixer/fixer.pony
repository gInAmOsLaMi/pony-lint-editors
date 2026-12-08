primitive PonyLintFixer
  """Conservative source transformations for supported pony-lint rules."""

  fun apply(lines: Array[String] ref, diagnostic: LintDiagnostic val): Bool =>
    """
    Applies one diagnostic to mutable source `lines`. Returns true only when a
    verified rule-specific transformation changed the source.
    """
    let index = diagnostic.line - 1
    if index >= lines.size() then return false end
    try
      match diagnostic.rule
      | "style/operator-spacing" =>
        return fix_operator_spacing(lines, index)
      | "style/blank-lines" =>
        return _remove_blank(lines, index)
      | "style/docstring-leading-blank" =>
        return _remove_docstring_blank(lines, index)
      | "style/match-case-indent" =>
        return _align_match_case(lines, index)
      | "style/array-literal-format" =>
        return _array_literal(lines, index)
      | "style/type-alias-format" =>
        return _type_alias(lines, index)
      end
      let current = lines(index)?
      match fix_line(diagnostic.rule, current)
      | let replacement: String val =>
        lines(index)? = replacement
        return true
      end
    end
    false

  fun fix_line(rule: String val, line: String val): (String val | None) =>
    """
    Returns a replacement for `line` when `rule` has a verified local fix.
    Returns `None` when the rule needs file context or human judgment.
    """
    if rule == "style/docstring-format" then
      return _docstring(line)
    elseif rule == "safety/exhaustive-match" then
      return _exhaustive_match(line)
    elseif rule == "style/match-no-single-line" then
      return _multiline_match(line)
    elseif rule == "style/assignment-indent" then
      return _assignment_indent(line)
    elseif rule == "style/trailing-whitespace" then
      return _trailing_whitespace(line)
    elseif rule == "style/comment-spacing" then
      return _comment_spacing(line)
    elseif rule == "style/partial-call-spacing" then
      return _replace(line, ") ?", ")?")
    elseif rule == "style/partial-spacing" then
      return _replace(line, "()?", "() ?")
    elseif rule == "style/testlist-nodoc" then
      return _testlist_nodoc(line)
    end
    None

  fun fix_operator_spacing(lines: Array[String] ref, index: USize): Bool =>
    """
    Moves a leading `is` onto the previous line. Returns false when `index`
    does not identify the expected two-line pattern.
    """
    if (index == 0) or (index >= lines.size()) then return false end
    try
      let current = lines(index)?
      let trimmed = current.clone()
      trimmed.strip()
      if not trimmed.at("is ", 0) then return false end
      let previous = lines(index - 1)?
      lines(index - 1)? = previous + " is"
      let indent = _indent(current)
      lines(index)? = indent + trimmed.substring(3)
      true
    else
      false
    end

  fun _remove_blank(lines: Array[String] ref, index: USize): Bool =>
    try
      if lines(index)?.size() != 0 then return false end
      lines.delete(index)?
      true
    else
      false
    end

  fun _remove_docstring_blank(lines: Array[String] ref, index: USize): Bool =>
    if index == 0 then return false end
    try
      let previous = lines(index - 1)?.clone()
      previous.strip()
      if previous != "\"\"\"" then return false end
      _remove_blank(lines, index)
    else
      false
    end

  fun _align_match_case(lines: Array[String] ref, index: USize): Bool =>
    try
      let current = lines(index)?
      let trimmed = current.clone()
      trimmed.strip()
      if not trimmed.at("|", 0) then return false end
      var cursor = index
      while cursor > 0 do
        cursor = cursor - 1
        let candidate = lines(cursor)?
        let start = _first_non_space(candidate)
        if candidate.at("match ", start.isize()) then
          let indent = candidate.substring(0, start.isize())
          lines(index)? = indent + (consume trimmed)
          return true
        end
      end
      false
    else
      false
    end

  fun _array_literal(lines: Array[String] ref, index: USize): Bool =>
    try
      let current = lines(index)?
      let start = current.find("[")?.usize()
      if (start + 1) < current.size() then
        let next = current(start + 1)?
        if (next != ' ') and (next != ']') then
          lines(index)? = current.substring(0, (start + 1).isize()) + " " +
            current.substring((start + 1).isize())
          return true
        end
      end
      if _first_non_space(current).usize() == start then return false end
      let indent = _indent(current)
      let before: String val = current.substring(0, start.isize())
      let after = current.substring((start + 1).isize())
      lines(index)? = before + "\n" + indent + "  [ " + (consume after)
      true
    else
      false
    end

  fun _type_alias(lines: Array[String] ref, index: USize): Bool =>
    try
      let current = lines(index)?
      let trimmed = current.clone()
      trimmed.strip()
      if trimmed.size() == 0 then return false end
      if trimmed.at("(", 0) or trimmed.at("|", 0) or trimmed.at("&", 0) then
        if (trimmed.size() > 1) and (trimmed(1)? != ' ') then
          lines(index)? = _indent(current) + trimmed.substring(0, 1) + " " +
            trimmed.substring(1)
          return true
        end
      end
      if trimmed.at(")", (trimmed.size() - 1).isize()) and
        (trimmed.size() > 1) and (trimmed(trimmed.size() - 2)? != ' ')
      then
        lines(index)? = current.substring(0, (current.size() - 1).isize()) +
          " )"
        return true
      end
      let start = current.find(" is (")?.usize()
      let indent = _indent(current)
      lines(index)? = current.substring(0, (start + 4).isize()) + "\n" +
        indent + "  ( " + current.substring((start + 5).isize())
      true
    else
      false
    end

  fun _docstring(line: String val): (String val | None) =>
    try
      let start = line.find("\"\"\"")?.usize()
      let indent: String val = line.substring(0, start.isize())
      let content = line.substring((start + 3).isize())
      if content.size() == 0 then return None end
      if (content.size() >= 3) and
        content.at("\"\"\"", (content.size() - 3).isize())
      then
        let text = content.substring(0, (content.size() - 3).isize())
        return indent + "\"\"\"\n" + indent + (consume text) + "\n" +
          indent + "\"\"\""
      end
      indent + "\"\"\"\n" + indent + (consume content)
    else
      None
    end

  fun _exhaustive_match(line: String val): (String val | None) =>
    try
      let start = line.find("match ")?.usize()
      if line.contains("\\exhaustive\\") then return None end
      line.substring(0, (start + 6).isize()) + "\\exhaustive\\ " +
        line.substring((start + 6).isize())
    else
      None
    end

  fun _multiline_match(line: String val): (String val | None) =>
    if line.size() < 4 then return None end
    try
      let match_start = line.find("match ")?.usize()
      let branch_start = line.find(" | ", match_start.isize())?.usize()
      if not line.at(" end", (line.size() - 4).isize()) then return None end
      let indent = _indent(line)
      let head: String val = line.substring(0, match_start.isize()) +
        line.substring(match_start.isize(), branch_start.isize())
      let branch = line.substring((branch_start + 3).isize(),
        (line.size() - 4).isize())
      head + "\n" + indent + "| " + (consume branch) + "\n" + indent + "end"
    else
      None
    end

  fun _assignment_indent(line: String val): (String val | None) =>
    try
      let position = line.find(" = ")?.usize()
      let left: String val = line.substring(0, (position + 2).isize())
      let right = line.substring((position + 3).isize())
      if right.size() == 0 then return None end
      left + "\n" + _indent(line) + "  " + (consume right)
    else
      None
    end

  fun _trailing_whitespace(line: String val): String val =>
    var last = line.size()
    while last > 0 do
      let byte = try line(last - 1)? else ' ' end
      if (byte != ' ') and (byte != '\t') then break end
      last = last - 1
    end
    line.substring(0, last.isize())

  fun _comment_spacing(line: String val): (String val | None) =>
    try
      let start = line.find("//")?.usize()
      let content = line.substring((start + 2).isize())
      if content.size() == 0 then return None end
      let trimmed = content.clone()
      trimmed.lstrip()
      line.substring(0, (start + 2).isize()) + " " + (consume trimmed)
    else
      None
    end

  fun _testlist_nodoc(line: String val): (String val | None) =>
    for keyword in ["class"; "actor"; "primitive"; "struct"].values() do
      try
        let start = line.find(keyword + " ")?.usize()
        let position = start + keyword.size() + 1
        return line.substring(0, position.isize()) + "\\nodoc\\ " +
          line.substring(position.isize())
      end
    end
    None

  fun _replace(line: String val, old: String val, replacement: String val):
    (String val | None)
  =>
    try
      let start = line.find(old)?.usize()
      line.substring(0, start.isize()) + replacement +
        line.substring((start + old.size()).isize())
    else
      None
    end

  fun _first_non_space(line: String val): USize =>
    var size: USize = 0
    for byte in line.values() do
      if (byte != ' ') and (byte != '\t') then break end
      size = size + 1
    end
    size

  fun _indent(line: String val): String val =>
    line.substring(0, _first_non_space(line).isize())
