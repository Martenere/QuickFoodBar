#!/usr/bin/env bash
# Search the client's API names (see QuickFoodBar/dev/ApiDump.lua). In game, "/qfb api" saves them.
#
# Usage: scripts/api.sh WORD [WORD ...]   # the names that hold every word: scripts/api.sh item spell
#        scripts/api.sh                   # every name
# Needs WOW_DIR (and Lua 5.1, see LUA) in .env; WOW_ACCOUNT picks the account folder.
set -euo pipefail
. "$(dirname "$0")/env.sh"
require_wow
file="$("$ROOT/scripts/selftest.sh" --path)"
[[ -n "$file" && -f "$file" ]] || die "no saved variables file yet: log in with the addon once."
lua51 "$ROOT/scripts/api.lua" "$file" "$@"
