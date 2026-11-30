# line-manager-expanded

A Transport Fever 3 mod.

## The manual

The **Transport Fever 3 Modding Manual** is the source of truth for this project:
https://wiki.transportfever3.com/doku.php?id=modding:start

Before writing or changing mod files, scripts, or metadata, check the relevant page of the manual and follow it. Fetch it again instead of working from memory, because the wiki is still being filled in. If the manual and these notes disagree, the manual wins. Update these notes when that happens.

Key pages (all under `https://wiki.transportfever3.com/doku.php?id=`):

| Topic | Page |
|---|---|
| Lua/Teal syntax | `modding:general:syntax` |
| Mod folder layout, `mod.json`, `modinfo.json`, `strings.json` | `modding:general:moddefinition` |
| Mod params and script hooks | `modding:general:modscripts` |
| Base config (overridable settings) | `modding:scripting:baseconfig` |
| Resource types and paths | `modding:general:resourcetypes` |
| Guidelines and validation requirements | `modding:general:guidelines` |
| Best practices | `modding:general:bestpractice` |
| Publishing | `modding:general:publishing` |
| Localizations | `modding:misc:localizations` |
| Mod tags (allowed values for `tags`) | `modding:general:modtags` |
| Scripting API (incomplete) | `modding:scripting:api` |
| In-game console | `modding:tools:ingame#console` |

Full scripting reference: https://wiki.transportfever3.com/script-doc/

The manual's "Game Scripts" and "User Interface" pages are still marked "Coming Soon". For UI or event APIs, use the script-doc reference. If it doesn't cover something, say so. Don't guess an API.

## Mod layout (per the manual)

```
<author>_<modname>/
  _metadata/
    modinfo.json        # required: name (≤32 chars), summary (≤100), authors, tags, ...
    description.html    # optional
    0.png, 1.png ...    # optional, 1920x1080
  content/              # game resources, mirroring the base game's structure
    mod.script.tl       # optional Teal script (functions referenced from mod.json)
  mod.json              # required: modId, revision, severityAdd/Remove, params, scripts
  strings.json          # optional translations: { "en": {...}, "de": {...} }
```

## Rules to follow

- `modId`: only `a-z`, `0-9`, `_`. Use the `<author>_<modname>` form. Bump `revision` on every publish. Change `modId` for incompatible updates.
- Script hooks are referenced as `"<modid>::<file>@<function>"`: `preRunScript`, `runScript`, `postRunScript`. Prefer `postRunScript` for resource changes through `api.res.*`.
- Scripts are Lua/Teal. Every variable must be `local`, because the game doesn't support globals. Use `ug_require "::/..."` to import.
- Lua arrays are 1-indexed, but `defaultIndex` in `mod.json` params is 0-indexed.
- Read param values with `allModParams[getCurrentModId()].<key>`.
- Use only the official TF3 scripting API.
- Text files must be UTF-8 without BOM. File and folder names must be lowercase, with no spaces or special characters.
- Don't include executables, shell or batch scripts, or source assets (.psd, .fbx) in the shipped mod.
- Set `severityRemove` correctly.
- Write content and descriptions in English. Add other languages through `strings.json`.
- Debug with the in-game console and `debugPrint(table)`.
