---
name: release
description: Get what is on main ready to ship as one QuickFoodBar release - checks, release notes, version - and stop before the tag.
argument-hint: [version]
disable-model-invocation: true
---

# Release: from main to a tag

Step 4 of the loop (`/flow`). It packs what the builds since the last tag left on main. Each
build was reviewed and checked in game on its own, so this skill does not review them again.

A pushed tag publishes to CurseForge and GitHub and cannot be taken back. Stop before it.

## 1. What is in it

On main, with nothing uncommitted in `QuickFoodBar/`. List the commits since the last tag
(`git describe --tags --abbrev=0`) and say in a few lines what a player gets. If a feature branch
with a finished build is not merged, ask.

## 2. Checks

- `scripts/test.sh` passes.
- `scripts/check.sh --tested` says the last self-test passed on this code. If not, run
  `scripts/check.sh suites` in the background and ask the user for the command.
- If more than one build landed since the last tag, start the `neutral-reviewer` agent once on the
  whole diff (`git diff <last tag>..HEAD` written to `.briefs/release.diff`), with only that path
  and the question how the changes work together. Skip it for a single build.

## 3. Version and notes

- Propose the version: a fix raises the last number, a feature the middle one. The user confirms.
  The version lives only in the tag.
- In `CHANGELOG.md`, set the first line to `# QuickFoodBar <version>`. Merge the lines until the
  file fits its limits and reads as one note for players.
- Commit it, then run `scripts/check_release_notes.sh v<version>` (it reads the commit).

## 4. Stop

Report the checks, the notes, and what you could not check. Show the two commands and do not run
them until the user says so in this session:

```
git tag v<version>
git push origin main v<version>
```
