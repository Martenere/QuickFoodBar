# QuickFoodBar

A small addon for the WoW Forever client. Hold a key, and the food and drink in your bags show up
in a list at the mouse. Click one, or press 1-9, to eat or drink it.

![QuickFoodBar: hold a key, pick food or drink at the mouse](screens/demo.gif)

![QuickFoodBar in the Blizzlike, Neutral and Modern styles](screens/summary.png)

## Why

I made this for myself. While leveling I got tired of dragging new food and drink onto my action
bars every time I picked up something better. This lists whatever is in my bags instead, so the bars
can stay as they are.

## How it works

- Hold the key to open the list. Let go to close it. You can also set it to open on one press, or
  put a button on your action bar instead of using a key.
- The list opens at the mouse, best item first. It can also open at a fixed spot, which you move in
  Edit Mode.
- Each row shows a short version of the item's effect: health and mana, per second, and buffs such
  as `+10 Sta` or `+5% XP`.
- Reads item texts in English and German clients. On a German client the effects use German labels
  (`+10 Ausd`, `+5% EP`); the settings are still in English.
- Food or drink that only restores health or mana is greyed out while that is full.
- Tabs for All, Food and Drink. Point at a tab or scroll the mouse wheel to change.
- Three styles: Blizzlike (with a few variants), Neutral and Modern.

## Install

Download the newest `QuickFoodBar-<version>.zip` from
[Releases](https://github.com/Martenere/QuickFoodBar/releases).

Unzip it into `World of Warcraft/_forever_/Interface/AddOns/`. You should get
`AddOns/QuickFoodBar/QuickFoodBar.toc`.

If you get an extra folder, such as `AddOns/QuickFoodBar-v0.2.0/QuickFoodBar/`, the game does not
see the addon. Move the inner `QuickFoodBar` folder up one level into `AddOns/`, and delete the
empty `QuickFoodBar-v0.2.0` folder.

Start the game. A welcome window helps you set a key or an action bar button. `/qfb help` shows a
short overview. The settings are in Options > AddOns > QuickFoodBar.

## Development

The addon is in `QuickFoodBar/`. The repo root holds the tooling. The tests need Lua 5.1.
Machine paths go in `.env`: copy `.env.example` and set `WOW_DIR` (and `LUA` if `lua5.1` is not
on PATH).

```sh
scripts/test.sh                          # run the tests
git config core.hooksPath scripts/hooks  # optional: run the tests on every commit
scripts/sync.sh                          # copy the addon into the game
scripts/selftest.sh --wait               # wait for /qfb selftest in game, then print its report
scripts/package.sh                       # build a release zip into .release/ to check locally
```

A version tag (`git tag -a v0.2.0 -m "..."`, then push it) releases: the
[BigWigs packager](https://github.com/BigWigsMods/packager) builds the zip (see `.pkgmeta`),
uploads it to CurseForge and publishes a GitHub release. Releases leave out the development tools
(`dev/` and the `@debug@` blocks in `Load.xml` and the TOC).

Add `--watch` to `sync.sh` to copy on every save, then `/reload` in game.
`/qfb selftest` runs checks in the real client and saves a report that `scripts/selftest.sh` reads,
so an agent can check its own changes in game.
`.claude/skills/wow-selftest/SKILL.md` explains the loop.
The screenshots are made with `scripts/screens.sh`, which runs
[wow-ui-sim](https://github.com/Osso/wow-ui-sim) in Docker.

## Thanks

- [FlareUI](https://github.com/malkkav/FlareUI) by Malkkav
  ([CurseForge](https://www.curseforge.com/wow/addons/flareui)). Its radial menu was the starting
  point and inspiration for this addon. The first versions were a wheel built on that code (MIT
  licensed) before it became a list.
- [wow-ui-sim](https://github.com/Osso/wow-ui-sim) by Osso. It runs the addon outside the game, so
  the screenshots of the styles above are made without opening WoW.

## License

MIT. See [LICENSE](LICENSE).
