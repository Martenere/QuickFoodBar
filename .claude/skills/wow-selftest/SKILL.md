---
name: wow-selftest
description: Check QuickFoodBar in the real WoW Forever client without the player copying output back. Use after changing QuickFoodBar/ when a change must be seen in game (layout, real API, real tooltip texts, Lua errors), after a new client build, or when asked to "test in game", "run the selftest" or "check it in the client".
---

# In-game self-test loop

`/qfb selftest` runs checks inside the real client and saves the report in the addon's saved
variables. `scripts/selftest.sh` reads that file. The player only types one command. You read the
results and fix the code yourself.

How it works: an addon cannot write files. The client writes saved variables only on a reload or
logout. So `/qfb selftest` reloads (the newest synced code loads) and, 3 s after entering the
world, runs the probe: it opens the list, sends it item-data bursts and opens it again, about 2 s
in all, counting through wrappers that exist only during the probe (the list flashes open for that
time). Then every check runs; `refresh`, `scan` and `tooltips` read the probe's numbers. Then it
shows a popup: the player clicks Reload (or presses Enter), and the
client writes the report to disk. A timer cannot reload by itself: the client allows `ReloadUI`
only from a key press or click.
Code: `QuickFoodBar/dev/Diagnostics.lua` (checks and flow), `QuickFoodBar/core/SelfTest.lua` (runner).

## Setup (once per machine)

1. `.env` in the repo root, from `.env.example`: `WOW_DIR` (the folder that holds `_forever_`),
   and `LUA` if `lua5.1` is not on PATH. The scripts stop with a message when it is missing.
2. `scripts/sync.sh`. The first install, and any change to `QuickFoodBar.toc`, needs a full
   client restart. A `/reload` is not enough. Ask the player for that restart once.

## The loop

1. Change the code and run `scripts/test.sh`. Fix it until it passes. The fakes catch most things
   faster than the game does.
2. Run `scripts/check.sh` with a background shell, so you are told when it ends. It syncs
   (`scripts/sync.sh`) and then waits for the report (`scripts/selftest.sh --wait 900`).
3. Ask the player to type `/qfb selftest` in game, then click Reload in the popup that comes a few
   seconds later. If you need to see the list, ask for `/qfb selftest shots` instead. Say why in
   one short sentence.
4. When the watcher returns, read its output. Exit code 0 means every check passed, 1 means a
   check failed, 2 means no report (timed out, or nothing saved yet).
   - `scripts/selftest.sh --check NAME` prints one check's data in full. `--full` prints all of it.
   - With `shots`, the output ends with the screenshot paths, per style in `Skins.ORDER` the tab the list opens on, then the Buffs tab when the bags hold buff items.
     Open them with your file reader: they are images.
5. Fix the code and repeat from step 1. Once the cause is clear, turn what you learned into a
   spec, so the fakes catch it next time without the game.

## Each UI suite (`/qfb selftest suites`)

To check the addon with each bar addon suite, ask for `/qfb selftest suites` and start
`scripts/check.sh suites` in the background (a sync, then `scripts/selftest.sh --wait-suites 1800`).
The command runs the self-test with Blizzard's UI,
then once per installed suite in `Suites.LIST` (`dev/Suites.lua`) with only that suite on. The player
clicks Reload at each popup (one reload per step). The last step puts their addons back as they were.
`--suites` prints the last finished run: per suite its summary, failures and `anchor` data.
`/qfb selftest suites restore` stops a run halfway and restores the addons. Each suite needs the macro
on one of its bars, set up by the player once.

## Dev window

`/qfb dev`, or the "Development commands" key binding, opens a window with the dev commands
(`DevMenu.COMMANDS` in `dev/DevMenu.lua`). Keys 1-9 run them. It ships only in dev builds.

## What the checks save

| Check   | Data                                                              | Fails when                                    |
|---------|-------------------------------------------------------------------|-----------------------------------------------|
| client  | version, build, interface, TOC interface                          | the TOC `Interface` differs from the client's |
| api     | optional API that is missing                                      | API the addon needs is missing                |
| bags    | slot, food and still-loading counts                               | never                                         |
| effects | per food item: tooltip lines, Use text, parsed effect, shown text | a loaded Use text gives no text to show       |
| entries | what `App.Entries()` returns now (what the list shows)            | never                                         |
| buffactive | per buff entry: item, kind, Use spell, whether the player has its aura and whether the list greys it (`active`); every effect the client lists per weapon (0 main hand, 1 off hand), with its type | never |
| list    | the list opened in each style: position, size, row names          | the list is partly off screen                 |
| refresh | refreshes while the list is open: over 1.5 s of real events (item data, and the frames in which the player's auras or weapon effects changed: `effectFrames`), 300 synthetic item-data events for other items, 300 in one frame for an item the list waits for; which events are listened to while open and after close | more real refreshes than frames that allow one (waited item data, or an aura or weapon effect change), a burst for other items refreshes, the waited burst makes other than 1 refresh, or the list's or first-use events are listened to when nothing is open |
| scan    | items the bag scan read item data for (and may have asked to load) | any of them is not food or drink              |
| tooltips | tooltip reads on the first and the second open                    | the second open reads more tooltips than items without a whole Use text |
| selection | per select mode: the lit item before and after a refresh (the last row is lit first) | the refresh lit another item           |
| texts   | the reference items' tooltip lines, Use text and spell description, and the client strings, in the client's language | an item or its spell is still loading (run it again) |
| table   | how the reference items' and bag food's texts compare with the effect table: exact, changed, without XP, stale, unknown, or parsed differently | a text is stale, unknown or parsed differently (harvest the English texts again) |
| anchor  | the action slots that hold the macro, and the button the list opens by, with its edges | the macro is on a slot but no shown button was found |
| errors  | errors the addon reported in this session                         | any error was reported                        |

The `effects` tooltip lines are the real client texts. They are the source for parser fixtures.
`tests/pinned/` changes only when the user approves it, so put new cases in a spec outside it.

`QuickFoodBarSelfTest.errors` is saved on every reload, not only by a self-test run. A plain
`scripts/selftest.sh` after the player has been playing shows the last session's Lua errors.

## Adding a check

To check something new, add a check to `dev/Diagnostics.lua`:

```lua
SelfTest.Add("name", function(t)
	t.data.whatever = value           -- saved; frames, functions and secret values are made safe
	t:Expect(condition, "message")    -- records a problem when false
end)
```

An error inside a check fails only that check, with a stack trace. The check list is open, so
`tests/diagnostics_spec.lua` keeps passing. Keep a check if it will stay useful. Remove a one-off
probe before committing. Run `scripts/test.sh` and `scripts/sync.sh` as usual.

## Limits

- The game must be running and the player logged in. You cannot start or drive it. Never send
  keystrokes or clicks to the client (AutoHotkey, computer use): automating input breaks
  Blizzard's terms and puts the player's account at risk. Reading the saved file and screenshots is fine.
- In combat, the probe (so `refresh`, `scan` and `tooltips` get no numbers), `list`, `selection`
  and the screenshots are skipped. The report says so.
- If the player closed the popup with Later, the report waits in memory. Any `/reload` or logout
  writes it.
- Do not edit the saved variables file while the game runs: the client overwrites it.
- The report is per account (`WTF/Account/<account>`). `WOW_ACCOUNT` in `.env` picks one. By
  default the scripts use the folder changed last.
