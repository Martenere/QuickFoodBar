#!/usr/bin/env bash
# Comment rules a script can decide (part of scripts/test.sh); what needs judgement is asked by
# scripts/hooks/commit-msg:
#   - a comment block in QuickFoodBar/ is at most MAX_LINES lines, except the header of a file
#   - no comment describes a change: that goes in the commit message
set -euo pipefail
cd "$(dirname "$0")/.."

MAX_LINES=3
history='\b(previously|used to|anymore|this (fix|change)|(before|after) the (fix|change)|the old (code|version|behaviou?r)|(was|were) (changed|removed|moved)|no longer (does|needs|uses|calls|runs))\b'
failed=0

long="$(find QuickFoodBar -name '*.lua' -exec awk -v max="$MAX_LINES" '
	function finish() { if (run > max && start > 1) print file ":" start ": " run " lines"; run = 0 }
	FNR == 1 { finish(); file = FILENAME }
	/^[ \t]*--/ { if (!run) start = FNR; run++; next }
	{ finish() }
	END { finish() }' {} +)"
if [[ -n "$long" ]]; then
	echo "comments: longer than $MAX_LINES lines. Keep the contract and the non-obvious why; the rest belongs in a spec:" >&2
	echo "$long" >&2
	failed=1
fi

found="$(find QuickFoodBar tests scripts -name '*.lua' -not -path 'tests/fixtures/*' -exec grep -HniE -- "--.*$history" {} + || true)"
if [[ -n "$found" ]]; then
	echo "comments: these describe a change; put that in the commit message:" >&2
	echo "$found" >&2
	failed=1
fi
exit "$failed"
