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
- Food or drink that only restores health or mana is greyed out while that is full.
- Tabs for All, Food and Drink. Point at a tab or scroll the mouse wheel to change.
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
short overview. The settings are in Options > AddOns > QuickFoodBar.

## Development

The addon is in `QuickFoodBar/`. The repo root holds the tooling.

```sh
scripts/test.sh                          # run all specs on host Lua 5.1
git config core.hooksPath scripts/hooks  # once per clone: run the tests on commit
scripts/sync.sh --watch                  # copy the addon into the game on every save, then /reload
scripts/screens.sh                       # screenshot the styles out of game (needs Docker)
```

`scripts/sync.sh` copies the folder instead of using a symlink, because WoW under Proton skips
symlinked addon folders. Set `WOW_ADDONS=...` to change the target. `scripts/screens.sh` uses
[wow-ui-sim](https://github.com/Osso/wow-ui-sim).

## Thanks

- [FlareUI](https://github.com/malkkav/FlareUI) by Malkkav
  ([CurseForge](https://www.curseforge.com/wow/addons/flareui)). Its radial menu was the starting
  point and inspiration for this addon. The first versions were a wheel built on that code (MIT
  licensed) before it became a list.
- [wow-ui-sim](https://github.com/Osso/wow-ui-sim) by Osso. It runs the addon outside the game, so
  the screenshots of the styles above are made without opening WoW.

## License

MIT. See [LICENSE](LICENSE).
