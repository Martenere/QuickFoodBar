# AGENTS.md

WoW addon for the WoW Forever client. The addon lives in `ConsumableWheel/`; the repo root is tooling only.

- Layers: `core/` is pure Lua (no WoW API), `adapters/` reads the WoW API, `ui/` draws, `App.lua` holds use cases, `Main.lua` wires WoW.
- Run `scripts/test.sh` before you commit. Do not change existing tests or `tests/pinned/` unless the user asks.
- After changing `ConsumableWheel/`, run `scripts/sync.sh` so the user can test it in game.
