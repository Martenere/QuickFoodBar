---
name: build
description: Build a change to QuickFoodBar from its brief - code, neutral review of the diff, in-game check, changelog.
argument-hint: <name-of-the-brief>
disable-model-invocation: true
---

# Build: from a brief to main

Step 3 of the loop (`/flow`). The brief is `.briefs/$ARGUMENTS.md`. If it is not there, stop and
say so: a small fix needs no build, anything else needs `/design` first.

This skill holds the steps that are the same for every change. Everything about this change is in
the brief. Where the two disagree, ask.

## 1. Before code

Read the brief. Ask its "Ask first" questions and wait for the answers. Work on a branch unless
the brief says main.

## 2. Build

- Build what the brief asks and no more. Something else you find goes in the final report.
- `scripts/test.sh` passes. Existing tests and `tests/pinned/` stay as they are.
- If the approach in the brief turns out wrong, stop and tell the user. Do not design a new one
  here: that goes back to `/design`.

## 3. Neutral review of the diff, before the game

Commit, then write the diff to `.briefs/<name>.diff` (`git diff main...HEAD`). Start the
`neutral-reviewer` agent with the paths of the brief and the diff, and nothing else: no summary,
no opinion.

- Give the user its decision and findings as they came.
- Fix the confirmed findings here. Say which ones you leave and why.
- If a fix changes the approach and not only the code, review again.

## 4. In-game check, once

Run `scripts/check.sh suites` in the background (plain `scripts/check.sh` when the brief asks only
for that) and ask the user for the command it prints. Fix and repeat until every check passes.
What the client taught you goes into a fake or a spec.

## 5. Changelog

Add what a player will notice to `CHANGELOG.md`, written for players. How many lines, and whether
they are fixes or features, is yours to judge.

The file holds only the coming release, under the first line `# QuickFoodBar next`. If it still
shows the last release, replace those notes. `/release` puts the version in.

## 6. Report and stop

- Each item of the brief: done or open.
- The reviewer's decision, and the findings you did not fix.
- The self-test result.
- What you added to the changelog.

Then ask whether to merge into main. Do not tag and do not push.
