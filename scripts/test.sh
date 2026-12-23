#!/usr/bin/env bash
# Check the comments (check_comments.sh), then run all specs on Lua 5.1 (lua5.1 on PATH, or LUA in .env).
set -euo pipefail
. "$(dirname "$0")/env.sh"
cd "$ROOT"
bash scripts/check_comments.sh
mapfile -t specs < <(find tests -name '*_spec.lua' | sort)
lua51 tests/run.lua "${specs[@]}"
