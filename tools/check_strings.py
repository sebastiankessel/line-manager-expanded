#!/usr/bin/env python3
"""Checks the mod's translations (dev only, not shipped).

Collects every _("...") literal in the mod's Lua files and every param name, tooltip and value in
mod.json, and reports each one that a locale of strings.json lacks. Also checks that every
translation keeps the {placeholders} of its key, and that the mod's text files are UTF-8 without BOM.
Exits 0 and prints OK when all is well.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
MOD = ROOT / "src" / "kesso247_line_manager_stats"
LOCALES = ["en", "de", "fr", "it", "es", "nl", "ja", "ko", "pl", "pt_BR", "ru", "zh_CN", "zh_TW"]
# The game's own texts: translated by the game in every locale (base/strings/<locale>/LC_MESSAGES/
# base.mo, checked for build 40444).
GAME_STRINGS = {"Vehicles", "Stops", "{total} of Lifetime ({age} Remaining)", "Lifetime Reached", "On", "Off"}
TEXT_SUFFIXES = {".lua", ".json", ".txt", ".md", ".html"}

LITERAL = re.compile(r'(?<![\w.])_\(\s*"((?:[^"\\]|\\.)*)"\s*\)')
PLACEHOLDER = re.compile(r"\{\w+\}")


def own_keys():
    keys = []
    for path in sorted(MOD.rglob("*.lua")):
        for match in LITERAL.finditer(path.read_text(encoding="utf-8")):
            keys.append(bytes(match.group(1), "utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8"))
    mod = json.loads((MOD / "mod.json").read_text(encoding="utf-8"))
    for param in mod.get("params") or []:
        keys += [param["name"], param["tooltip"]] + list(param.get("values") or [])
    seen, result = set(), []
    for key in keys:
        if key not in seen and key not in GAME_STRINGS:
            seen.add(key)
            result.append(key)
    return result


def main():
    problems = []
    for path in sorted(MOD.rglob("*")):
        if path.is_file() and path.suffix in TEXT_SUFFIXES:
            data = path.read_bytes()
            if data.startswith(b"\xef\xbb\xbf"):
                problems.append(f"{path.relative_to(ROOT)}: starts with a BOM")
            try:
                data.decode("utf-8")
            except UnicodeDecodeError as err:
                problems.append(f"{path.relative_to(ROOT)}: not UTF-8 ({err})")
    strings = json.loads((MOD / "strings.json").read_text(encoding="utf-8"))
    keys = own_keys()
    for locale in LOCALES:
        table = strings.get(locale)
        if table is None:
            problems.append(f"{locale}: locale missing")
            continue
        missing = [k for k in keys if k not in table]
        for key in missing:
            problems.append(f"{locale}: missing {key!r}")
        for key in keys:
            value = table.get(key)
            if value is not None and sorted(PLACEHOLDER.findall(value)) != sorted(PLACEHOLDER.findall(key)):
                problems.append(f"{locale}: placeholders differ in {key!r} -> {value!r}")
            if value is not None and not value.strip():
                problems.append(f"{locale}: empty translation of {key!r}")
    unused = sorted(set(strings.get("en", {})) - set(keys))
    for key in unused:
        problems.append(f"en: unused key {key!r}")
    extra = sorted(set(strings) - set(LOCALES))
    for locale in extra:
        problems.append(f"{locale}: not a game locale")
    if problems:
        print("\n".join(problems))
        print(f"{len(problems)} problem(s), {len(keys)} own keys")
        return 1
    print(f"OK ({len(keys)} own keys, {len(LOCALES)} locales)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
