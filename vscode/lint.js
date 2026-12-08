"use strict";

const { spawn } = require("node:child_process");

function parseDiagnostics(output) {
  const diagnostics = [];
  const pattern = /^(.*):(\d+):(\d+): error\[([^\]]+)\]: (.*)$/;
  for (const line of output.split(/\r?\n/)) {
    const match = pattern.exec(line);
    if (!match) continue;
    diagnostics.push({
      path: match[1],
      line: Number(match[2]),
      column: Number(match[3]),
      rule: match[4],
      message: match[5],
    });
  }
  return diagnostics;
}

function runFixer(executable, useCorral, cwd, paths) {
  const args = [];
  if (useCorral) args.push("--corral");
  args.push(...paths);
  return new Promise((resolve, reject) => {
    const child = spawn(executable, args, { cwd });
    let stdout = "";
    let stderr = "";
    child.stdout.on("data", (data) => { stdout += data; });
    child.stderr.on("data", (data) => { stderr += data; });
    child.on("error", reject);
    child.on("close", (code) => {
      if (code === 0) {
        resolve({ stdout, stderr, diagnostics: parseDiagnostics(stdout + stderr) });
      } else {
        reject(new Error(`pony_lint_fixer exited with ${code}: ${stderr || stdout}`));
      }
    });
  });
}

module.exports = { parseDiagnostics, runFixer };
