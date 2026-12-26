#!/usr/bin/env bash
# Export the Use texts harvested in game ("/qfb harvest", see QuickFoodBar/dev/Harvest.lua) to
# tests/fixtures/effect_texts_<locale>.lua, the test data of the language packs. An enUS export
# also writes the effect table every language uses (scripts/effect_data.lua) and the camp and weapon
# item IDs (scripts/buff_items.lua).
#
# Usage: scripts/harvest.sh                     # export every harvested language
#        scripts/harvest.sh deDE                # export one
#        scripts/harvest.sh --wait deDE [secs]  # wait for a finished harvest of deDE to be saved
#                                               # (default 1800 s), then export it
# Needs WOW_DIR (and Lua 5.1, see LUA) in .env.
set -euo pipefail
. "$(dirname "$0")/env.sh"
require_wow
EXPORT="$ROOT/scripts/harvest_export.lua"

saved() { "$ROOT/scripts/selftest.sh" --path 2>/dev/null || true; }
finished_since() { # 1 when the saved harvest of $1 is finished and was started at or after $2
	local file
	file="$(saved)"
	[[ -n "$file" && -f "$file" ]] || { echo 0; return; }
	lua51 "$EXPORT" "$file" list |
		awk -v l="$1" -v t="$2" '$1 == l && $2 == 1 && $3 >= t { found = 1 } END { print found ? 1 : 0 }'
}

export_one() {
	lua51 "$EXPORT" "$(saved)" "$1" "$ROOT/tests/fixtures/effect_texts_$1.lua"
	if [[ "$1" == enUS ]]; then
		(cd "$ROOT" && lua51 -e 'dofile("scripts/effect_data.lua").Write()')
		(cd "$ROOT" && lua51 scripts/buff_items.lua "$(saved)")
	fi
}

if [[ "${1:-}" == "--wait" ]]; then
	locale="${2:?--wait needs a locale, like deDE}"
	timeout="${3:-1800}"
	since=$(($(date +%s) - 5)) # a harvest started before the wait is old, even when a reload saves it again
	echo "Waiting up to ${timeout}s for a finished $locale harvest. In game: /qfb harvest, then Reload when it asks."
	end=$((SECONDS + timeout))
	until [[ "$(finished_since "$locale" "$since")" == 1 ]]; do
		((SECONDS < end)) || { echo "No finished $locale harvest after ${timeout}s."; exit 2; }
		sleep 3
	done
	export_one "$locale"
	exit 0
fi

file="$(saved)"
[[ -n "$file" && -f "$file" ]] || die "no saved variables yet: run /qfb harvest in game first."
mkdir -p "$ROOT/tests/fixtures"
if [[ -n "${1:-}" ]]; then
	export_one "$1"
else
	lua51 "$EXPORT" "$file" list | while read -r locale _; do export_one "$locale"; done
fi
