#!/usr/bin/env bash
# The in-game check in one step: copy the addon to the game (sync.sh), then wait for the self-test
# report (selftest.sh). Run it in a background shell, then ask the player for the command it prints.
# Usage: scripts/check.sh [seconds]         # sync, then wait for "/qfb selftest"
#        scripts/check.sh suites [seconds]  # sync, then wait for "/qfb selftest suites"
#        scripts/check.sh --tested          # no sync: did the last self-test pass on this code?
# Exit code: that of selftest.sh. With --tested: 0 yes, 1 no (it says why).
set -euo pipefail
. "$(dirname "$0")/env.sh"

if [[ "${1:-}" == "--tested" ]]; then
	require_wow
	no() {
		echo "not tested: $*. Run scripts/check.sh and the self-test in game." >&2
		exit 1
	}
	game="$FOREVER/Interface/AddOns/QuickFoodBar"
	[[ -d "$game" ]] || no "the addon is not in the game's AddOns folder"
	diff -rq "$ROOT/QuickFoodBar" "$game" >/dev/null || no "the game's copy differs from QuickFoodBar/"
	saved="$("$ROOT/scripts/selftest.sh" --path 2>/dev/null)" && [[ -f "$saved" ]] || no "there is no self-test report"
	at="$(lua51 "$ROOT/scripts/selftest_report.lua" "$saved" at)"
	((at > 0)) || no "there is no self-test report"
	[[ -z "$(find "$game" -type f -newermt "@$at" -print -quit)" ]] || no "the game's copy changed after the last self-test"
	"$ROOT/scripts/selftest.sh" >/dev/null || no "the last self-test has a failed check (scripts/selftest.sh shows it)"
	echo "tested: the last self-test passed on this code."
	exit 0
fi

"$ROOT/scripts/sync.sh"
if [[ "${1:-}" == "suites" ]]; then
	exec "$ROOT/scripts/selftest.sh" --wait-suites "${2:-1800}"
fi
exec "$ROOT/scripts/selftest.sh" --wait "${1:-900}"
