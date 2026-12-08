#!/usr/bin/env python3
import pathlib
import shutil
import tomllib

ROOT = pathlib.Path(__file__).resolve().parents[1]
with (ROOT / "zed/extension.toml").open("rb") as source:
    manifest = tomllib.load(source)
assert manifest["id"] == "pony-lint-fixer"
assert manifest["grammars"]["pony"]["rev"]
with (ROOT / "zed/languages/pony/config.toml").open("rb") as source:
    language = tomllib.load(source)
assert language["name"] == "Pony"
assert language["path_suffixes"] == ["pony"]

installed = ROOT / "installed/zed/pony-lint-fixer"
installed.mkdir(parents=True, exist_ok=True)
for name in (
    "extension.toml",
    "README.md",
    "NOTICE.md",
    "settings.example.json",
    "tasks.example.json",
):
    shutil.copy2(ROOT / "zed" / name, installed / name)
shutil.copytree(ROOT / "zed/languages", installed / "languages", dirs_exist_ok=True)
print(installed)
