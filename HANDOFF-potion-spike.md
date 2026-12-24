# Handoff: potion key spike (parked 2026-12-25)

This note lives only on the branch `spike/potion-macro`. It must not reach `main`: the hooks and the
release workflow refuse it (`scripts/check_handoff.sh`). Before merging, move what is still true into
code, specs or the commit message, then `git rm` this file.

## The question

Players ask for potions in the addon. The list cannot open in combat (secure buttons are locked), so
the spike tested the cheapest alternative: no list, only a key per purpose ("use my best healing
potion", "use my best mana potion") that the addon keeps filled out of combat.

Two stop rules were set before the spike. Both passed in the real client (1.60.1 build 71619, enUS,
self-test run 58).

## What was proved

- **A prepared secure macro button fires in combat.** `type = "macro"` with `macrotext` works on an
  addon's `SecureActionButtonTemplate` button, clicked through a `CLICK Name:LeftButton` binding
  declared in `Bindings.xml`.
- **Fall-through works.** With lines `/use item:858` (not owned) then `/use item:118`, the client
  skipped the first and used the second: count 4 to 3, cooldown 120 s.
- **Presses on cooldown do nothing.** Seven more presses in the same fight used nothing.
- **Item counts and cooldowns are readable in combat** (`C_Item.GetItemCount`,
  `C_Container.GetItemCooldown`): not secret values.
- **Classification needs no new parser rules in English.** `Potions.Kind` (an effect that only
  restores health or mana at once) was right for all 12 healing and mana potions, both rejuvenation
  potions, and gave no kind to swiftness, free action, invulnerability, fire protection, an elixir,
  a flask and a bandage.
- **All potions are item class 0, subclass 1**, the low-level healing ones too. Elixirs are
  subclass 2, flasks 3, bandages 7, healthstones 8.
- The button is registered for `AnyDown` and `AnyUp`; with the client's `ActionButtonUseKeyDown = 1`
  each press logged two clicks and used the potion once.

## Problems found

- **The buttons are empty after login.** The bags are not filled when `PLAYER_ENTERING_WORLD` fires,
  and the spike reads them again only when combat starts or ends. A real version must listen for bag
  changes out of combat. Today `Main.lua` listens to `BAG_UPDATE_DELAYED` only while the list is open,
  and `tests/refresh_cost_spec.lua` and the self-test's `refresh` check hold it to that.
- **Healthstones are not recognised.** The text is "Instantly restores 150 life"; "life" is not a
  resource word in `core/effect/lang/enUS.lua`. Dark and Demonic Runes are class 7 and cost life.
- **Whipper Root Tuber is food (subclass 5)** with an instant heal. The spike leaves out everything
  in the food subclass.
- One press out of combat used nothing with 4 potions and no cooldown. Probably full health; not
  confirmed.

## Not tested

- The real macro (`/qfb potion heal` puts it on the cursor; `EditMacro` keeps it up to date).
- A mana potion: none was in the bags.
- Writing the buttons at `PLAYER_REGEN_DISABLED`: it ran, but the bags had not changed.
- Any language but enUS. deDE has sentence rules. The other seven read effects from
  `core/effect/EffectData.lua` by spell ID, and that table holds food spells only: `dev/Harvest.lua`
  would have to harvest subclass 1 too.
- A healthstone or rune next to a potion in one macro: they have their own cooldown, so one press
  may use both.

## What is on the branch

- `QuickFoodBar/core/list/Potions.lua`: pure. `Kind(effect)`, `Plan(items)`, `Macro(items, limit)`.
  Spec: `tests/core/list/potions_spec.lua`. This is the only part that would ship as it is.
- `QuickFoodBar/dev/PotionSpike.lua`: development only (stripped from releases). The two buttons,
  the macros, the log, `/qfb potion [heal|mana|decoy|clear]` and the self-test check `potions`.
  Spec: `tests/dev/potion_spike_spec.lua`.
- `Bindings.xml` (debug block), `Load.xml`, `Main.lua`: the wiring.
- `scripts/check_handoff.sh` and its hooks: generic, keep them when this note goes.

To run it again: `scripts/sync.sh`, `/reload`, bind "Spike: use the best healing potion", then
`/qfb selftest` and `scripts/selftest.sh --check potions`. `/qfb potion decoy` toggles a first line
for a potion the player does not own; it was left on in the owner's client.

## Decisions for the owner before building

- Build it at all. An earlier decision (2026-12-24) kept the addon to food and drink; this spike
  reopened it and only showed that it is feasible and cheap.
- Delivery: the analysis recommended building it into QuickFoodBar, not a second addon.
- Scope: healing and mana keys only, or also healthstones, the action bar macro, a settings row.
- How to keep the keys filled out of combat without paying for bag events all the time.
