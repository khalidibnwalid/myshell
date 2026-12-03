#!/usr/bin/env python3
"""Launcher source: notes recently opened in Obsidian, and its vaults.
usage: obsidian-recent.py QUERY   prints  title<TAB>folder<TAB>obsidian:// address  (at most 5 lines)"""
import json, os, sys, urllib.parse

query = (sys.argv[1] if len(sys.argv) > 1 else "").lower().split()
home = os.path.expanduser("~")
cfg = os.environ.get("XDG_CONFIG_HOME", f"{home}/.config")
notes, folders = [], []


def match(text):
    return all(q in text.lower() for q in query)


def row(name, detail, path):
    return f"{name}\t{detail}\tobsidian://open?path={urllib.parse.quote(path, safe='')}"


try:
    vaults = json.load(open(f"{cfg}/obsidian/obsidian.json")).get("vaults", {}).values()
except Exception:
    vaults = []
# the vault used last first
for v in sorted(vaults, key=lambda v: v.get("ts", 0), reverse=True):
    root = v.get("path", "")
    if not os.path.isdir(root):
        continue
    vault = os.path.basename(root.rstrip("/"))
    if match(vault):
        folders.append(row(vault, "Vault", root))
    try:
        recent = json.load(open(f"{root}/.obsidian/workspace.json")).get("lastOpenFiles", [])
    except Exception:
        continue
    for rel in recent:
        path = os.path.join(root, rel)
        # only notes and canvases: the list also names pictures and folders
        name, ext = os.path.splitext(os.path.basename(rel))
        if ext not in (".md", ".canvas") or not match(rel) or not os.path.isfile(path):
            continue
        notes.append(row(name, os.path.join(vault, os.path.dirname(rel)).rstrip("/"), path))
for line in (folders[:1] + notes + folders[1:])[:5]:
    print(line)
