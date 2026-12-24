#!/usr/bin/env bash
# Handoff notes (HANDOFF*.md) belong to a parked branch: they must never be on main or in a release.
# Called by the hooks (pre-commit and pre-merge-commit on main, pre-push to main or of a version tag)
# and by the release workflow.
# Usage: scripts/check_handoff.sh            # the staged files
#        scripts/check_handoff.sh <commit>   # the files of that commit
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ $# -gt 0 ]]; then files="$(git ls-tree -r --name-only "$1")"; else files="$(git ls-files)"; fi
found="$(grep -iE '(^|/)HANDOFF[^/]*\.md$' <<<"$files" || true)"
[[ -n "$found" ]] || exit 0

echo "handoff: a handoff note belongs to a parked branch and must not be on main or in a release." >&2
echo "Move what is still true into the code, the specs or the commit message, then git rm:" >&2
echo "$found" >&2
exit 1
