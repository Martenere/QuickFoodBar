---
name: design
description: Design a change to QuickFoodBar before any code is written - approach, a spike in the game when client behaviour is unknown, a neutral review of the plan, and a written brief for the build session. Use when the flow skill points here, or when the user asks to design, plan, spike or brief a feature.
argument-hint: <short-name-of-the-change>
---

# Design: from an idea to a brief

Step 2 of the loop (`/flow`). This session ends with a brief, not with code. The only files you
write are the brief, and spike code on a `spike/<name>` branch that is never merged.

## 1. Approach

Work in plan mode until the user agrees (enter it if you are not in it).

- Start from the problem, not from a solution. Check it against the decisions in memory first: a
  change that reverses one needs the user to say so.
- Give the options worth weighing, and for each what the player gets and what it costs to keep
  working later (data to keep up by hand, texts per language, client rules).
- Recommend one, and ask the user what only they can decide.

## 2. Spike, only when the client is unknown

If the approach rests on client behaviour nobody has checked (an API, a tooltip text, what a UI
suite does), find out before you plan around it.

- On the spike branch, measure the unknown in the client (`wow-selftest` skill; `scripts/check.sh`
  syncs and waits for the report).
- Say before the run what result would end the idea.
- Keep what the client showed, in the brief. Throw the code away.

## 3. Neutral review of the plan

Run the review before you ask the user to approve the plan: the plan they approve is the reviewed
one. In plan mode you cannot write to `.briefs/`, so give the reviewer the plan file's path instead.

Write the plan to `.briefs/<name>.plan.md`. Start the `neutral-reviewer` agent with that path and
nothing else: no summary, no opinion, not what you expect it to find. Give the user its decision
and findings as they came, then what you would change. If the approach changes after this review,
review again.

## 4. The brief

When the user approves the plan, that is not a go to build. Write `.briefs/<name>.md` (git ignores
the folder) with these parts, each as long as the change needs:

1. **Goal**: one sentence, from the player's side.
2. **Approach**: the decisions made, each with its reason, and what the spike showed.
3. **Must not change**: behaviour, files and tests to leave alone.
4. **Proof**: the specs to add, named by what they pin, and the self-test checks that must pass
   in game (plain or `suites`, and in which client languages).
5. **Ask first**: what the build session must ask the user before it starts.
6. **Done**: what the final report must show.

Then stop. Tell the user to open a new session and type `/build <name>`.
