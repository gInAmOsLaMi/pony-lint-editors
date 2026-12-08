# Pony Lint Fixer for Zed

Provides Pony language metadata, Tree-sitter highlighting, and an external formatter backed by `pony_lint_fixer`.

## Install

Open Zed's Extensions page, choose **Install Dev Extension**, and select this `zed/` directory. Zed compiles the pinned Tree-sitter grammar when needed.

Set `pony_lint_fixer` and `pony-lint` on `PATH`, then merge `settings.example.json` into your Zed settings. Replace `/absolute/path/to/pony-lint-editors` with the actual bundle path. `format_on_save` is off by default so fixes happen only when you invoke **editor: format**. Enable it only if you want supported fixes applied on every save.

`tasks.example.json` also provides a workspace lint/fix task. Add it to `.zed/tasks.json` in a project.

The formatter writes remaining lint output to stderr and writes only the fixed source to stdout, as Zed's external-formatter protocol requires.

## MCP server

Merge `mcp-settings.example.json` into your Zed settings and replace the command with the absolute path to `build/pony_lint_mcp`. This uses Zed's documented `context_servers` interface and needs no Rust shim. The server exposes `lint` and `fix` tools over newline-delimited JSON-RPC stdio.

The pinned grammar and queries come from `tree-sitter-grammars/tree-sitter-pony` at revision `73ff874ae4c9e9b45462673cbc0a1e350e2522a7` (MIT).
