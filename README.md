# Pony Lint Editors

A shareable Pony lint-fixing package for editors and coding agents. It runs `pony-lint`, applies conservative rule-specific fixes, and leaves unsupported diagnostics visible for human or agent review.

The bundle contains:

- `pony_lint_fixer`: a command-line fixer for any Pony workspace.
- `pony_lint_mcp`: a Model Context Protocol server with `lint` and `fix` tools.
- `vscode/`: a VS Code extension with diagnostics and whole-document formatting.
- `zed/`: a Zed language package, external formatter, task example, and MCP settings.
- `skills/pony-lint-fixer/`: an installable skill for coding agents.

## Requirements

- Pony 0.78.2 or later and `pony-lint`.
- Python 3.11 or later for packaging and integration tests.
- Node.js for VS Code parser tests and running the extension.
- Corral for projects that resolve packages through Corral.
- Zed 1.31 or later for the supplied MCP settings example. Other MCP clients can use the same stdio server.

No Rust toolchain is required. The Zed MCP integration uses the documented `context_servers` settings interface, not a Rust extension shim.

## Build and install

Clone the repository
```bash
   git clone https://github.com/gInAmOsLaMi/pony-lint-editors).git
   cd pony-lint-editors
```

From this directory:

```sh
./install.sh
```

The installer builds both executables, runs tests, creates the VS Code `.vsix`, and installs all components under `installed/`. It does not write to home-directory editor folders.

To build and test without packaging:

```sh
make
make test
```

To run the complete package build:

```sh
make package
```

To run lint on the fixer package:

```sh
make lint
```

For a fast compiler check without linking:

```sh
printf '{"query":"status","id":1}\n' | pony-agent-server pony_lint_mcp
```

## Command-line usage

Run the fixer from the Pony workspace root:

```sh
/path/to/pony-lint-editors/build/pony_lint_fixer <path>...
```

Examples:

```sh
# Lint and fix one package through Corral
pony_lint_fixer --corral src/my_package

# Use pony-lint directly
pony_lint_fixer src/my_package

# Fix the current workspace
pony_lint_fixer --corral .
```

The fixer writes supported changes to source files, reruns the linter up to eight times, prints the number of changes, and prints the remaining diagnostics. Use version control or another backup before running it. Unsupported diagnostics are not suppressed.

The Zed formatter wrapper at `bin/pony-lint-format` writes lint output to stderr and only fixed source to stdout. Set `PONY_LINT_FIXER` to override the executable and `PONY_LINT_CORRAL=0` to bypass Corral.

## MCP usage

Start `pony_lint_mcp` from the workspace root. It reads one JSON-RPC message per line on stdin and writes only JSON-RPC messages on stdout. Logs go to stderr.

Supported methods:

- `initialize`
- `notifications/initialized`
- `notifications/cancelled`
- `ping`
- `tools/list`
- `tools/call`
- `shutdown`
- `exit`

Tools:

- `lint`: run `pony-lint` without modifying files.
- `fix`: apply supported fixes and return the change count and remaining diagnostics.

Both tools accept:

```json
{
  "paths": ["src/my_package"],
  "corral": true
}
```

`paths` defaults to `["."]`; `corral` defaults to `true`. One tool call runs at a time so concurrent edits cannot overlap.

### Zed MCP setup

Merge `zed/mcp-settings.example.json` into your Zed settings and replace the example command with the absolute path to `build/pony_lint_mcp`. Open the project in Zed, then check **Settings → AI → MCP Servers** for an active server. In the Agent Panel, ask for `lint` before `fix` when you want to review diagnostics first.

## VS Code setup

Run `python3 tools/package_vscode.py` to create `build/pony-lint-0.1.0.vsix`. Install it with:

```sh
code --install-extension build/pony-lint-0.1.0.vsix
```

For an isolated extensions directory:

```sh
code --extensions-dir /path/to/extensions --install-extension build/pony-lint-0.1.0.vsix
```

Set `ponyLint.fixerPath` to the absolute fixer path. `ponyLint.useCorral` defaults to true. Saving a Pony file applies supported fixes and publishes remaining diagnostics. **Format Document**, **Pony Lint: Fix Current File**, and **Pony Lint: Fix Workspace** use the same engine.

## Zed editor setup

Open **Extensions → Install Dev Extension** and select `zed/`. Merge `zed/settings.example.json` into your Zed settings and replace the example formatter path with the absolute path to `bin/pony-lint-format`. `format_on_save` is off by default. `zed/tasks.example.json` provides an optional workspace fix task.

The grammar is pinned to `tree-sitter-grammars/tree-sitter-pony` revision `73ff874ae4c9e9b45462673cbc0a1e350e2522a7`. See `zed/NOTICE.md`.

## Agent skill setup

Install the skill into a project's `.opencode/skills` directory:

```sh
./install-agent-skill.sh /path/to/project/.opencode/skills
```

Or use the bundled copy under `installed/agent-skills/pony-lint-fixer`. The skill tells agents how to apply the same supported fixes and verify the result without guessing at semantic changes.

## Supported automatic fixes

The fixer implements these rules from the [official rule reference](https://www.ponylang.io/use/linting/rule-reference/):

| Rule | Automatic behavior |
| --- | --- |
| `safety/exhaustive-match` | Add `\exhaustive\` when pony-lint has proved exhaustiveness. |
| `style/array-literal-format` | Move the opening bracket and add required bracket spacing. |
| `style/assignment-indent` | Move a multiline right-hand side below `=`. |
| `style/blank-lines` | Remove a flagged blank line. |
| `style/comment-spacing` | Normalize a line comment to one following space. |
| `style/docstring-format` | Put docstring delimiters on their own lines. |
| `style/docstring-leading-blank` | Remove a blank line immediately after an opening docstring delimiter. |
| `style/match-case-indent` | Align a case `|` with its opening `match`. |
| `style/match-no-single-line` | Expand a single-line match into multiple lines. |
| `style/operator-spacing` | Move a leading `is` to the previous line. Other operator cases remain manual. |
| `style/partial-call-spacing` | Replace `) ?` with `)?` at a call site. |
| `style/partial-spacing` | Replace `()?` with `() ?` in a declaration. |
| `style/testlist-nodoc` | Add `\nodoc\` to a `TestList` declaration. |
| `style/trailing-whitespace` | Remove trailing spaces and tabs. |
| `style/type-alias-format` | Fix multiline union/intersection spacing and opening-parenthesis placement. |

## Diagnostics left for review

The fixer does not rename public APIs, create prose, or perform semantic refactors. It leaves `acronym-casing`, general `call-argument-format`, `control-structure-alignment`, `dot-spacing`, `file-naming`, `hard-tabs`, `indentation-size`, `lambda-spacing`, `line-length`, `member-naming`, `method-declaration-format`, `module-naming`, `module-docstring`, `prefer-chaining`, `public-docstring`, `type-naming`, `type-parameter-format`, and unsupported `operator-spacing` cases visible.

This boundary prevents an automatic pass from inventing documentation, changing a public name, guessing indentation semantics, or rewriting strings and expressions without enough context.

## Tests

`make test` runs:

- Pony diagnostic and source-transformation unit tests.
- A CLI fixture that verifies source rewriting and remaining diagnostics.
- MCP `initialize`, `tools/list`, `lint`, `fix`, and shutdown checks.
- VS Code diagnostic-parser tests.
- VSIX and Zed manifest/package validation.

Use `./build/pony_lint_mcp_test` for the Pony MCP integration test alone.

## Acknowledgments
Built for the [Pony programming language](https://ponylang.io) and [`ponylang/ponyc`](https://github.com/ponylang/ponyc). Build flags and platform presets derive from official [Building `ponyc` from Source](https://ponylang.io) and [Custom `ponyc` Builds](https://ponylang.io) documentation. Special thanks to the Pony Developers & Contributors.
