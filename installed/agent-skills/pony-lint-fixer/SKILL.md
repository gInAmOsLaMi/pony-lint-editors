---
name: pony-lint-fixer
description: Apply conservative pony-lint fixes with the bundled Pony fixer, preserve unsupported diagnostics, and verify Pony projects. Load before running or implementing pony-lint fixes in any project.
---

# Pony Lint Fixer

Use the bundled `pony_lint_fixer` and `pony_lint_mcp` to apply supported fixes without inventing semantic changes.

Load `pony-skills` and `pony-ref` before Pony work. Load `pony-prose` and `pony-comments` before writing code, comments, docstrings, or documentation.

## Workflow

1. Read the project's `AGENTS.md` files.
2. Run `pony_lint_fixer --corral <path>` from the project root when Corral supplies package paths. Omit `--corral` for direct `pony-lint` execution.
3. Read the change count and remaining diagnostics. The fixer rewrites files; review the changes.
4. Do not manually apply unsupported rules as if they were automatic. Rename APIs, write documentation, and refactor expressions only after inspecting their context.
5. Use `pony-agent-server <package>` for a fast compile check when available.
6. Run `pony-lint`, project compilation, and project tests. Report remaining diagnostics and verification separately.

The official rules are at <https://www.ponylang.io/use/linting/rule-reference/>. The supported automatic subset is listed in [references/rules.md](references/rules.md).

## MCP

Use `lint` to inspect without modifying files. Use `fix` only when supported fixes should be written. Both accept `paths` and `corral`. One tool call runs at a time.

## Boundaries

Never claim that a diagnostic was fixed because it disappeared from a filtered report. Run the complete linter again. Do not suppress rules to make output look clean. Do not claim formatting proves compilation or runtime behavior; each needs its own check.
