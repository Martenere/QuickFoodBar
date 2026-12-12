#!/usr/bin/env bash
# Run all specs on host Lua 5.1.
set -euo pipefail
cd "$(dirname "$0")/.."
find tests -name '*_spec.lua' | sort | xargs lua5.1 tests/run.lua
