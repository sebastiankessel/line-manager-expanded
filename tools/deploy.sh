#!/usr/bin/env bash
# Adapted from UI Overhaul by maxblan (https://github.com/maxblan/ui-overhaul), tools/deploy.sh,
# commit fad37645c118ca1289fc86528469d81781d929df.
# Copyright (c) 2026 maxblan. MIT License: see THIRD_PARTY_NOTICES.md. The copyright notice and the
# permission notice there apply to this file.
#
# Copies the mod into the Transport Fever 3 staging area (where the game loads local mods), or
# removes it again. Dev only, not shipped.
#
# Publishing writes _metadata/mod.io_fileid.txt into the staging copy; it links the mod to its
# mod.io entry. Every _metadata file the repo lacks is copied back (commit it), so later uploads update
# the existing mod.io entry instead of creating a new one, and nothing Mod Hub wrote there is lost.
#
# Usage: tools/deploy.sh [--remove]
# The staging area is found automatically (macOS Steam); set TF3_STAGING to override.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
dir="$root/src/kesso247_line_manager_stats"
name="$(basename "$dir")"

remove=0
if [ "${1:-}" = "--remove" ]; then remove=1; fi

staging="${TF3_STAGING:-$(ls -d "$HOME/Library/Application Support/Steam/userdata/"*/3493540/local/staging_area 2>/dev/null | head -n 1)}"
[ -d "$staging" ] || { echo "staging area not found; set TF3_STAGING" >&2; exit 1; }

# Files the game wrote into the staging copy's _metadata (mod.io_fileid.txt after the first upload, a
# logo set in Mod Hub ...) that the repo lacks are copied back first, so replacing the copy loses none.
if [ -d "$staging/$name/_metadata" ]; then
	for file in "$staging/$name/_metadata/"*; do
		[ -f "$file" ] || continue
		base="$(basename "$file")"
		if [ ! -f "$dir/_metadata/$base" ]; then
			cp "$file" "$dir/_metadata/$base"
			echo "adopted _metadata/$base from the staging area; commit it"
		fi
	done
fi
rm -rf "${staging:?}/$name"
if [ "$remove" -eq 1 ]; then
	echo "removed  $name"
else
	python3 "$(dirname "$0")/content_index.py" # a file the list lacks may not load in the game
	cp -R "$dir" "$staging/$name"
	echo "deployed $name -> $staging/$name"
fi
