#!/usr/bin/env python3
"""Launcher source: folders and workspaces recently opened in VS Code (or VSCodium), or in
an editor built on it (Antigravity, Cursor, Windsurf).
usage: vscode-recent.py [--app DIR] QUERY   prints  title<TAB>path<TAB>path  (at most 5 lines)
DIR is the editor's folder in ~/.config; without it, VS Code and VSCodium are read."""
import json, os, sqlite3, sys, urllib.parse

args = sys.argv[1:]
app = None
if args[:1] == ["--app"]:
    app, args = args[1], args[2:]
query = (args[0] if args else "").lower().split()
home = os.path.expanduser("~")
dirs = (app,) if app else ("Code", "VSCodium", "Code - OSS")
dbs = [f"{home}/.config/{d}/User/globalStorage/state.vscdb" for d in dirs]
seen, out = set(), []

# current versions list every workspace they opened in storage.json, newest last
def from_storage():
    for d in dirs:
        f = f"{home}/.config/{d}/User/globalStorage/storage.json"
        try:
            spaces = json.load(open(f)).get("profileAssociations", {}).get("workspaces", {})
        except Exception:
            continue
        for uri in reversed(list(spaces)):
            if not uri.startswith("file://"):
                continue
            p = urllib.parse.unquote(uri[7:])
            if p in seen or not os.path.exists(p):
                continue
            seen.add(p)
            if not query or all(q in p.lower() for q in query):
                out.append((os.path.basename(p.rstrip("/")), p))


# older versions (and the forks) keep the list in the state database, newest first
def from_database():
    for db in dbs:
        if not os.path.exists(db):
            continue
        try:
            con = sqlite3.connect(f"file:{db}?mode=ro", uri=True, timeout=1)
            row = con.execute("SELECT value FROM ItemTable WHERE key='history.recentlyOpenedPathsList'").fetchone()
            con.close()
            entries = json.loads(row[0]).get("entries", []) if row else []
        except Exception:
            continue
        for e in entries:
            uri = e.get("folderUri") or e.get("fileUri") or (e.get("workspace") or {}).get("configPath") or ""
            if not uri.startswith("file://"):
                continue
            p = urllib.parse.unquote(uri[7:])
            if p in seen or not os.path.exists(p):
                continue
            seen.add(p)
            if query and not all(q in p.lower() for q in query):
                continue
            out.append((os.path.basename(p.rstrip("/")), p))


for read in ((from_database, from_storage) if app else (from_storage, from_database)):
    read()
for name, p in out[:5]:
    print(f"{name}\t{p.replace(home, '~')}\t{p}")
