# QuickFoodBar

WoW addon for the WoW Forever client (`## Interface: 16001`).

## Layout

- `QuickFoodBar/` — the addon. Only this folder is linked into the game.
- Everything else (editor config, docs, tooling) stays in the repo root.

## Dev setup

WoW under Proton skips symlinked addon folders, so the addon is copied into the game instead:

```sh
scripts/sync.sh          # copy once
scripts/sync.sh --watch  # copy on every save (needs inotify-tools)
```

Target: `_forever_/Interface/AddOns/QuickFoodBar` (override with `WOW_ADDONS=...`).

- Edit `.lua`/`.xml` → `/reload` in game.
- Add a new Lua file → list it in `Load.xml`, then `/reload`.
- Change `## ` fields in the `.toc` → restart the client.

## Tests

```sh
scripts/test.sh                          # run all specs on host Lua 5.1
git config core.hooksPath scripts/hooks  # once per clone: tests + pinned-test guard on commit
```

## Release

```sh
git tag v1.0.0
scripts/package.sh       # tests, then .release/QuickFoodBar-1.0.0.zip
```

The zip holds only the committed `QuickFoodBar/` folder, with `@project-version@` in the TOC
replaced by the version. Upload it to CurseForge by hand. `scripts/package.sh 1.0.0` sets the
version without a tag.
