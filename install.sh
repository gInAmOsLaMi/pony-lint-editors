#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$root/build"
compiler=${PONYC:-ponyc}
"$compiler" --debug --thin-lto -b pony_lint_fixer -o "$root/build" "$root/pony_lint_fixer"
"$compiler" --debug --thin-lto -b pony_lint_fixer_test -o "$root/build" "$root/pony_lint_fixer/tests"
"$compiler" --debug --thin-lto -b pony_lint_mcp -o "$root/build" "$root/pony_lint_mcp"
"$compiler" --debug --thin-lto -b pony_lint_mcp_test -o "$root/build" "$root/pony_lint_mcp/tests"
"$root/build/pony_lint_fixer_test"
"$root/build/pony_lint_mcp_test"
python3 "$root/tools/package_vscode.py"
python3 "$root/tools/install_zed.py"
"$root/install-agent-skill.sh" "$root/installed/agent-skills"
printf 'Bundle installed under %s/installed\n' "$root"
