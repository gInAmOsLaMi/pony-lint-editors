#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
target=${1:-"$root/installed/agent-skills"}
mkdir -p "$target/pony-lint-fixer/references"
cp "$root/skills/pony-lint-fixer/SKILL.md" "$target/pony-lint-fixer/SKILL.md"
cp "$root/skills/pony-lint-fixer/references/rules.md" "$target/pony-lint-fixer/references/rules.md"
printf 'Agent skill installed at %s/pony-lint-fixer\n' "$target"
