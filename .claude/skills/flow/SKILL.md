---
name: flow
description: Which step of the work loop comes next for a change to QuickFoodBar (design, build or release). Use when the user starts a change that adds a concept or a setting, touches more than one layer, or depends on client behaviour nobody has checked, and there is no brief for it yet. Also when the user asks "what now" or "which skill".
---

# The work loop

This is the only place the loop is described. The other skills hold their own steps.

1. **Size.** A small fix goes straight on main: change it, `scripts/test.sh`, commit. Stop here.
   It is not small when it adds a concept or a setting, touches more than one layer, or depends
   on client behaviour nobody has checked.
2. **`/design <name>`**: agree on the approach, spike in the game if the client is unknown, a
   neutral review of the plan, then a written brief in `.briefs/<name>.md`. No code on main.
3. **`/build <name>`**, in a new session: build the brief, neutral review of the diff, the
   in-game check, the notes for players in `CHANGELOG.md`. Only the user starts it.
4. **`/release`**, when the user wants to ship what is on main: checks, release notes, and it
   stops before the tag. Only the user starts it. One release can hold several builds.

## What to do now

Say which step this change is at, in one or two sentences, and why:

- No brief and not small: say so and start `/design`. Do not build in this turn, also when the
  fix looks obvious.
- `.briefs/<name>.md` exists and is not built: tell the user to open a new session and type
  `/build <name>`.
- Built, reviewed and checked in game: it waits on main for `/release`.

If the design changes after a review, that review no longer counts: review again.
