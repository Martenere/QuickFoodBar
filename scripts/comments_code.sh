#!/usr/bin/env bash
# The comments the staged changes add, and the "Comments-checked: <code>" line scripts/hooks/commit-msg
# asks for. Run it before committing to review them; prints nothing when no comment is added.
# The code comes from exactly those comments, so it changes when they do. Moved comments do not count.
set -euo pipefail
cd "$(dirname "$0")/.."

added="$(git diff --cached --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ -U0 -- '*.lua' ':!tests/fixtures' ':!QuickFoodBar/core/effect/EffectData.lua' | awk '
	function comment(line) {
		if (!match(line, /(^|[ \t])--/)) return ""
		line = substr(line, RSTART)
		sub(/^[ \t]+/, "", line); sub(/[ \t\r]+$/, "", line)
		return line ~ /^-+$/ ? "" : line
	}
	/^diff --git / { header = 1; next }
	/^@@/ { header = 0; next }
	header { if (/^\+\+\+ b\//) file = substr($0, 7); next }
	/^-/ { text = comment(substr($0, 2)); if (text != "") removed[text] = 1; next }
	/^\+/ { text = comment(substr($0, 2)); if (text != "") { n++; files[n] = file; texts[n] = text } }
	END {
		for (i = 1; i <= n; i++) if (!(texts[i] in removed)) {
			if (files[i] != last) { print files[i]; last = files[i] }
			print "  " texts[i]
		}
	}')"
[[ -n "$added" ]] || exit 0

printf '%s\n\nComments-checked: %s\n' "$added" "$(git hash-object --stdin <<<"$added" | cut -c1-8)"
