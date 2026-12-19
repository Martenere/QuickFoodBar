# AGENTS.md

WoW addon for the WoW Forever client. The addon lives in `QuickFoodBar/`; the repo root is tooling only.

- Layers: `core/` is pure Lua (no WoW API), `adapters/` reads the WoW API, `ui/` draws, `App.lua` holds use cases, `dev/` the in-game self-test and harvest (development tools), `Main.lua` wires WoW.
  Inside a layer, files sit in feature folders (`core/effect/`, `core/effect/lang/`, `core/list/`).
  File names stay unique: specs load modules by name (`Addon.Load({ "EffectParser" })`), so moving a
  file changes `Load.xml`, not the tests.
- Run `scripts/test.sh` before you commit. Do not change existing tests or `tests/pinned/` unless the user asks.
- After changing `QuickFoodBar/`, run `scripts/sync.sh` so the user can test it in game.
- To see a change in the real client, use the self-test loop (`.claude/skills/wow-selftest/SKILL.md`):
  the user types `/qfb selftest` and you read the report with `scripts/selftest.sh`. Don't ask the
  user to copy output back.
- Machine paths live in `.env` (see `.env.example`), never in scripts.
- Where knowledge goes: a client or game rule goes into the fakes or a spec first, so breaking it
  fails a test. Only what can't be tested goes into a comment: a contract, or why something
  non-obvious is right. Change history and rejected ideas go in the commit message. Delete a
  comment that a spec covers, that explains a change, or that names its callers.

## How we write tests

Tests pin behaviour, not implementation. A test fails only when something a player or a caller
would notice breaks. A change to internal code, a label, a colour or a size does not break it. If
every implementation change needs test changes, a failing test says nothing, and "do not change
existing tests" has no use.

- Test through the public entry point (`Effect.Parse`, `App.Entries`, `ListView`), not inner
  helpers.
- Do not repeat values from the code (pixels, colours, slider limits, label text, full defaults
  tables). Take them from the code (`Options.DEFAULTS`, `skin.metrics`, `EffectFormat`), or assert
  a relation: "the default lies in the range", "hover changes the colour and leave restores it".
- Check only the fields the test is about. When a new field, setting, rule, style or sample is
  added, existing tests must still pass unchanged: loop over the registry (`Skins.list`,
  `EffectRules.list`, `EditModeAnchor.SAMPLES`) instead of counting or naming its items.
- Find things by key, not by position (`RowFor(panel, "slideStep")`, not "the first checkbox").
- Remove fakes in `after_each`, so one failing test does not break the tests after it.
- Exact output is right only where the output is the behaviour: the formatter's text in
  `effect_format_spec.lua`.

`tests/pinned/` may be more exact on purpose, but only to pin the core flow: `food_wheel_spec.lua`
(the list from bags to rows) and `effect_client_texts_spec.lua` (the parsed structure of the real
client texts, the contract the formatter and App rely on). Do not add exact details to other tests
"to be safe".
