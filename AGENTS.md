# Pony Lint Editors

## Scope and architecture

This bundle is independent of the IRC bot. `pony_lint_fixer/diagnostic.pony` parses lint output, `fixer.pony` contains conservative transformations, and `engine.pony` applies them to files. The CLI and `pony_lint_mcp` share that engine. VS Code and Zed call the same executables.

The MCP server reads and writes one JSON-RPC message per line. stdout carries only protocol messages. Tool results contain lint reports; logs go to stderr. One tool call runs at a time to prevent concurrent edits.

## Required workflow

- Load `pony-skills` and `pony-ref` before project work. Load `pony-prose` and `pony-comments` before writing code.
- Use the official rule reference before adding a transformation: <https://www.ponylang.io/use/linting/rule-reference/>.
- When a local ponyc checkout is available, inspect `tools/pony-lint`, `tools/pony-agent-server`, and standard-library source instead of guessing APIs.
- Use `pony-agent-server` for fast package compile checks before full builds.
- Run `make test` and `make lint` before finishing. Run `make package` when changing installation output.
- Keep installation inside the bundle by default. Do not write into home-directory editor folders.

## Change rules

Every automatic transformation must map to a named pony-lint rule and have a focused test. Do not add fixes that rename APIs, invent docstrings, or guess at semantic rewrites. Leave uncertain cases in the final diagnostics.

Pass `Env`, authority tokens, and other required values explicitly across actor boundaries. Do not read another actor's fields through a `tag` reference. Keep process execution and file writing in the owning actor or pass those values into a new actor at construction.

When changing MCP behavior, test `initialize`, `tools/list`, the affected tool, and shutdown. When changing VS Code behavior, run the Node parser tests and rebuild the VSIX. When changing Zed metadata, validate both TOML manifests and the packaged files.

## Commands

- `make`: build the fixer.
- `make test`: run unit and integration tests.
- `make package`: build and install everything under `installed/`.
- `make lint`: lint the fixer source.
- `printf '{"query":"status","id":1}\n' | pony-agent-server pony_lint_mcp`: compile-check the MCP package.
- `./build/pony_lint_mcp_test`: test MCP stdio behavior with a Pony integration test.
