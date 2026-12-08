"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { parseDiagnostics } = require("../lint");

test("parses pony-lint diagnostics and ignores other output", () => {
  const output = [
    "Applied 2 supported fixes",
    "irc/message.pony:24:3: error[style/docstring-format]: opening delimiter",
    "irc/config.pony:2:1: error[safety/exhaustive-match]: add annotation",
  ].join("\n");
  const diagnostics = parseDiagnostics(output);
  assert.equal(diagnostics.length, 2);
  assert.deepEqual(diagnostics[0], {
    path: "irc/message.pony",
    line: 24,
    column: 3,
    rule: "style/docstring-format",
    message: "opening delimiter",
  });
  assert.equal(diagnostics[1].rule, "safety/exhaustive-match");
});

test("returns no diagnostics for non-matching output", () => {
  assert.deepEqual(parseDiagnostics("plain output\n"), []);
});
