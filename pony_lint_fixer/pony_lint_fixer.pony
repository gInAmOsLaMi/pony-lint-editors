"""
# Pony Lint Fixer

Runs `pony-lint`, parses its diagnostics, and applies conservative source fixes.
Unsupported diagnostics remain in the final report. Use `--corral` when the
linter must run through Corral to resolve project packages.
"""
