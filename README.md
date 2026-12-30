# QuickFoodBar

A small addon for the WoW Forever client. Hold a key, and the food and drink in your bags show up
in a list at the mouse. Click one, or press 1-9, to eat or drink it.

![QuickFoodBar: hold a key, pick food or drink at the mouse](screens/demo2.gif)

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
- Works with English, German and Spanish game clients. French, Portuguese, Russian, Korean and Chinese have
  their own abbreviations too, but are not tested in the game yet.
- Food or drink that only restores health or mana is greyed out while that is full.
- Tabs for All, Food and Drink. Point at a tab or scroll the mouse wheel to change.
- A Buffs tab shows your elixirs and flasks, scrolls, weapon items (sharpening stones, oils,
  poisons) and camp items, when you carry any. One click puts a weapon item on your weapon. An item
  whose effect is already active is greyed out. A setting turns the tab off, or only the
  kinds you do not want.
- Three styles: Blizzlike (with a few variants), Neutral and Modern.

## Install

Download the newest `QuickFoodBar-<version>.zip` from
[Releases](https://github.com/Martenere/QuickFoodBar/releases).

Unzip it into `World of Warcraft/_forever_/Interface/AddOns/`. You should get
`AddOns/QuickFoodBar/QuickFoodBar.toc`.

If you get an extra folder, such as `AddOns/QuickFoodBar-0.1.0/QuickFoodBar/`, the game does not
see the addon. Move the inner `QuickFoodBar` folder up one level into `AddOns/`, and delete the
empty `QuickFoodBar-0.1.0` folder.

Start the game. A welcome window helps you set a key or an action bar button. `/qfb help` shows a
short overview. The settings are in Options > AddOns > QuickFoodBar; typing `/qfb` opens them.

## Development

The addon is in `QuickFoodBar/`. The repo root holds the tooling. The tests need Lua 5.1.

```sh
scripts/test.sh                          # run the tests
git config core.hooksPath scripts/hooks  # optional: run the tests on every commit
scripts/sync.sh                          # copy the addon into the game (set WOW_DIR in .env)
scripts/package.sh                       # build the release zip into .release/
```

Add `--watch` to `sync.sh` to copy on every save (needs `inotify-tools`), then `/reload` in game.
The screenshots are made in game: `/qfb shots`, then `scripts/shots.sh` (needs ImageMagick).
`scripts/screens.sh` makes them out of game with
[wow-ui-sim](https://github.com/Osso/wow-ui-sim) in Docker.

## Thanks

- [FlareUI](https://github.com/malkkav/FlareUI) by Malkkav
  ([CurseForge](https://www.curseforge.com/wow/addons/flareui)). Its radial menu was the starting
  point and inspiration for this addon. The first versions were a wheel built on that code (MIT
  licensed) before it became a list.
- [wow-ui-sim](https://github.com/Osso/wow-ui-sim) by Osso. It runs the addon outside the game, so
  screenshots of the styles can be made without opening WoW.

## License

MIT. See [LICENSE](LICENSE).
