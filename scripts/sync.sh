#!/usr/bin/env bash
# Copy the addon into the WoW Forever AddOns folder.
# WoW under Proton ignores symlinked addon folders, so we sync a real copy.
# Usage: scripts/sync.sh          # sync once
#        scripts/sync.sh --watch  # sync on every change (needs inotify-tools)
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)/ConsumableWheel/"
DEST="${WOW_ADDONS:-$HOME/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns}/ConsumableWheel/"

sync() { rsync -a --delete "$SRC" "$DEST" && echo "synced $(date +%T)"; }

sync
if [[ "${1:-}" == "--watch" ]]; then
	while inotifywait -qq -r -e close_write,create,delete,move "$SRC"; do sync; done
fi
