"use strict";

const fs = require("node:fs");
const path = require("node:path");
const vscode = require("vscode");
const { runFixer } = require("./lint");

const collection = vscode.languages.createDiagnosticCollection("pony-lint");

function settings() {
  const config = vscode.workspace.getConfiguration("ponyLint");
  return {
    executable: config.get("fixerPath", "pony_lint_fixer"),
    useCorral: config.get("useCorral", true),
  };
}

function workspacePath(document) {
  const folder = vscode.workspace.getWorkspaceFolder(document.uri);
  return folder ? folder.uri.fsPath : path.dirname(document.uri.fsPath);
}

function publish(diagnostics, onlyFile) {
  const grouped = new Map();
  for (const item of diagnostics) {
    if (onlyFile && path.resolve(item.path) !== path.resolve(onlyFile)) continue;
    const uri = vscode.Uri.file(path.resolve(item.path));
    const range = new vscode.Range(
      Math.max(0, item.line - 1), Math.max(0, item.column - 1),
      Math.max(0, item.line - 1), item.column,
    );
    const diagnostic = new vscode.Diagnostic(range, item.message,
      vscode.DiagnosticSeverity.Error);
    diagnostic.source = item.rule;
    if (!grouped.has(uri.toString()) ) grouped.set(uri.toString(), { uri, items: [] });
    grouped.get(uri.toString()).items.push(diagnostic);
  }
  if (onlyFile) {
    const uri = vscode.Uri.file(onlyFile);
    collection.set(uri, grouped.get(uri.toString())?.items || []);
  } else {
    collection.clear();
    for (const entry of grouped.values()) collection.set(entry.uri, entry.items);
  }
}

async function fix(document) {
  if (document.isDirty) await document.save();
  const current = settings();
  const result = await runFixer(current.executable, current.useCorral,
    workspacePath(document), [document.uri.fsPath]);
  publish(result.diagnostics, document.uri.fsPath);
}

async function fixWorkspace() {
  const folders = vscode.workspace.workspaceFolders || [];
  const current = settings();
  for (const folder of folders) {
    const result = await runFixer(current.executable, current.useCorral,
      folder.uri.fsPath, [folder.uri.fsPath]);
    publish(result.diagnostics);
  }
}

function activate(context) {
  context.subscriptions.push(collection);
  context.subscriptions.push(vscode.commands.registerCommand("ponyLint.fixWorkspace", fixWorkspace));
  context.subscriptions.push(vscode.commands.registerCommand("ponyLint.fixFile", async () => {
    const editor = vscode.window.activeTextEditor;
    if (editor) await fix(editor.document);
  }));
  context.subscriptions.push(vscode.workspace.onDidSaveTextDocument(async (document) => {
    if (document.languageId === "pony") await fix(document);
  }));
  context.subscriptions.push(vscode.languages.registerDocumentFormattingEditProvider(
    { language: "pony", scheme: "file" },
    {
      async provideDocumentFormattingEdits(document) {
        await fix(document);
        const replacement = fs.readFileSync(document.uri.fsPath, "utf8");
        const last = document.lineAt(document.lineCount - 1);
        const range = new vscode.Range(new vscode.Position(0, 0), last.range.end);
        return [vscode.TextEdit.replace(range, replacement)];
      },
    },
  ));
}

function deactivate() {
  collection.dispose();
}

module.exports = { activate, deactivate };
