# QuickFoodBar

The food and drink in your bags, one key away. An addon for the WoW Forever client.

![QuickFoodBar in the Blizzlike, Neutral and Modern styles](screens/summary.png)

## What it does

Hold a key and a list of your food and drink opens at the mouse, the best item first. Click an item
or press 1-9 to eat or drink it. Let go of the key to close the list.

- **Reads the effects for you.** Each row shows what the item does in short: health and mana, per
  second, and buffs such as `+10 Sta` or `+5% XP`.
- **Greys out wasted items.** Food or drink that only restores health or mana is dimmed while that
  is full.
- **Filter by tab.** All, Food or Drink. Point at a tab or scroll the mouse wheel.
- **Open it your way.** Hold the key, or press once to keep the list open. Or put a button on your
  action bar instead of a key. The list opens at the mouse, or at a fixed spot that you move in
  Edit Mode.
- **Three styles.** Blizzlike (with dialog, tooltip and action bar variants), Neutral, and Modern
  (with an accent colour you choose).

## Install

Copy the `QuickFoodBar` folder into `World of Warcraft/_forever_/Interface/AddOns/`, then start
the game. A welcome window helps you set a key or an action bar button. Type `/qfb help` for a
quick overview, or open Options > AddOns > QuickFoodBar for the settings.

## Development

The addon is in `QuickFoodBar/`. The repo root holds the tooling.

```sh
scripts/test.sh                          # run all specs on host Lua 5.1
git config core.hooksPath scripts/hooks  # once per clone: run the tests on commit
scripts/sync.sh --watch                  # copy the addon into the game on every save, then /reload
scripts/screens.sh                       # screenshot the styles out of game (needs Docker)
```

`scripts/sync.sh` copies the folder instead of a symlink, because WoW under Proton skips symlinked
addon folders. Set `WOW_ADDONS=...` to change the target. `scripts/screens.sh` uses
[wow-ui-sim](https://github.com/Osso/wow-ui-sim); see the script for its settings.

## License

MIT. See [LICENSE](LICENSE).
