# Pony Lint Fixer for VS Code

Runs `pony_lint_fixer` on Pony files, publishes remaining `pony-lint` diagnostics, and supplies whole-document formatting through the same conservative fixer.

## Requirements

- VS Code 1.90 or later.
- `pony-lint` on `PATH`.
- `pony_lint_fixer` on `PATH`, or set `ponyLint.fixerPath` to its absolute path.
- Corral when `ponyLint.useCorral` is enabled (the default).

Save a Pony file or run **Pony Lint: Fix Current File** to apply supported fixes. **Pony Lint: Fix Workspace** processes each workspace folder. **Format Document** saves the file, applies fixes, and reloads the result. Rules without a safe automatic transformation remain as diagnostics.

Install the generated `.vsix` with:

```sh
code --install-extension pony-lint-0.1.0.vsix
```

To use an isolated extensions directory:

```sh
code --extensions-dir /path/to/extensions --install-extension pony-lint-0.1.0.vsix
```
