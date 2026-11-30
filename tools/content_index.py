#!/usr/bin/env python3
"""Writes src/<mod>/_content.json, the list of files under content/ that the game reads as the mod's
content cache (as UI Overhaul's tools/content_index.sh does). Run after adding or removing content
files. Dev only, not shipped."""
import json
import os
import pathlib

MOD = pathlib.Path(__file__).resolve().parent.parent / "src" / "skessel_line_manager_expanded"
content = MOD / "content"
files = sorted(
    os.path.relpath(os.path.join(root, name), content).replace(os.sep, "/")
    for root, _dirs, names in os.walk(content) for name in names
    if not name.startswith(".")
)
with open(MOD / "_content.json", "w", encoding="utf-8", newline="\n") as handle:
    handle.write(json.dumps({"archives": None, "files": files}, indent=4) + "\n")
print(f"{MOD.name}/_content.json: {len(files)} files")
