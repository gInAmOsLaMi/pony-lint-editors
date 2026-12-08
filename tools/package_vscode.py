#!/usr/bin/env python3
import json
import pathlib
import shutil
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
BUILD.mkdir(exist_ok=True)
package = json.loads((ROOT / "vscode/package.json").read_text(encoding="utf-8"))
version = package["version"]
vsix = BUILD / f"pony-lint-{version}.vsix"

manifest = f'''<?xml version="1.0" encoding="utf-8"?>
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011">
  <Metadata>
    <Identity Language="en-US" Id="pony-lint" Version="{version}" Publisher="eplok" />
    <DisplayName>Pony Lint Fixer</DisplayName>
    <Description xml:space="preserve">Pony diagnostics and conservative automatic fixes.</Description>
    <Tags>pony,lint,formatter</Tags>
    <GalleryFlags>Public</GalleryFlags>
    <Properties>
      <Property Id="Microsoft.VisualStudio.Code.Engine" Value="^1.90.0" />
      <Property Id="Microsoft.VisualStudio.Code.ExtensionKind" Value="Workspace" />
    </Properties>
  </Metadata>
  <Installation><InstallationTarget Id="Microsoft.VisualStudio.Code" /></Installation>
  <Dependencies />
  <Assets><Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" /></Assets>
</PackageManifest>
'''
content_types = """<?xml version="1.0" encoding="utf-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="json" ContentType="application/json" />
  <Default Extension="js" ContentType="application/javascript" />
  <Default Extension="md" ContentType="text/markdown" />
</Types>
"""

with zipfile.ZipFile(vsix, "w", zipfile.ZIP_DEFLATED) as archive:
    archive.writestr("extension.vsixmanifest", manifest)
    archive.writestr("[Content_Types].xml", content_types)
    for name in ("package.json", "extension.js", "lint.js", "README.md"):
        archive.write(ROOT / "vscode" / name, "extension/" + name)

installed = ROOT / "installed/vscode/pony-lint"
installed.mkdir(parents=True, exist_ok=True)
for name in ("package.json", "extension.js", "lint.js", "README.md"):
    shutil.copy2(ROOT / "vscode" / name, installed / name)
print(vsix)
print(installed)
