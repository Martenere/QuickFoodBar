# Effect parser redesign: plan

Goal: turn a food/drink "Use:" text into a neutral structure (parsing), and turn that structure into
list text (presentation), as two separate steps. Ground truth: the WoW Forever 1.60.1 client export
(`client-export-notes.md`). Wowhead Forever and Era texts (`food-effects-research.md`) are extra cases.

## 1. Data model (what `EffectParser.Parse(text)` returns)

A plain table. Callers must not change it (results are cached and shared).

```
Effect
  text       string     the Use text with client codes expanded ("|4Sec:Sec;" -> "Sec"), colour
                        codes removed, NBSP -> space. Spacing and line breaks are kept.
  restores   Restore[]  in text order
  buffs      Buff[]     in text order
  xp         { percent, source = "kills" | <words>, seconds = n|nil } | nil
  procs      { { action = "belch flame at enemies struck in melee", seconds = 600 } } (may be empty)
  seated     "eating" | "drinking" | nil
  cooldown   seconds | nil
  usableIn   "Arathi Basin" | nil
  feast      { seconds = 180, players = 40 } | nil
  drunk      true | nil        ("... and gets you drunk to boot")
  alcohol    "typical" | "fairly weak" | ... | nil   ("A typical alcoholic beverage.")
  other      string[]   sentences no rule understood, as written (with their full stop)
  partial    nil | reason string: the text looks partly loaded (see section 6)

Restore
  resource   "health" | "mana" | "energy" | "rage"
  amount     number | nil    nil when only a percent is given
  max        number | nil    upper bound of a range ("875 to 1,125")
  percent    number | nil    2 for "2% of your health", 100 for "100% health"
  timing     "instant" | "over" | "per_second"
  seconds    number | nil    "over 30 sec" -> 30, "per second for 25 sec" -> 25

Buff
  stat       canonical key: "stamina" "spirit" "strength" "agility" "intellect" "health"
             "attackPower" "spellDamage" "healingPower" "critChance" "hitChance" "defense"
             "movementSpeed" "manaRegen" "healthRegen" "skill"
  skill      "Fishing" | "Herbalism" | nil (stat = "skill")
  amount     number | nil    nil for "gain Stamina and Spirit"
  max        number | nil    "23 to 37"
  unit       "flat" | "percent" | "per5"
  sign       1 | -1          "decreases your Stamina by 5" -> -1
  seconds    number | nil
  permanent  true | nil      "when consumed"
  trigger    "well_fed" (after eating/drinking for a while: well fed, refreshed) | "use"
  zone       "Westfall" | nil  (the buff works only there)
  group      number          buffs from one phrase ("12 Stamina and Spirit") share a group
```

Rates (amount / seconds) are derived by the formatter, not stored. Numbers drop thousands
separators ("3,525" -> 3525) and keep decimals ("874.8").

## 2. Modules and files (all in `core/`, pure Lua, no WoW API)

Load order in `Load.xml`: EffectLex, EffectRules, EffectParser, EffectFormat, Effect, Groups.

| File | Namespace | Job |
|---|---|---|
| `core/EffectLex.lua` | `ns.EffectLex` | Text helpers: `Expand(text)` (client codes), `Sentences(text)` (lines -> sentences), `Number("1,125")`, `Seconds(n, "min")`, `Stat("Healing Power")` (stat words -> canonical key), `Resource("Mana")`, `Amount("875 to 1,125 health")`, `Items("A, B, and C")`. |
| `core/EffectRules.lua` | `ns.EffectRules` | The rule table. Each rule: `{ name, keys, pattern, apply, needs }`. `keys` = first words that can start the sentence (index for speed); no keys = generic rule tried on every sentence. `apply(result, ctx, captures...)` fills the result and returns true, or false when the captures do not make sense (the next rule is tried). `needs = "restore"`/`"buff"`: the sentence only makes sense next to that part (used for partial detection). Phrase helpers (restore lists, buff lists, stat changes) live here. |
| `core/EffectParser.lua` | `ns.EffectParser` | `Parse(text)`: expand -> split -> dispatch every sentence to rules -> partial checks -> result. Cache by exact text. |
| `core/EffectFormat.lua` | `ns.EffectFormat` | Presentation only. Label tables (short and long), `Summary(effect, "short"|"long")`, `Full(effect)`. Knows nothing about patterns. |
| `core/Effect.lua` | `ns.Effect` | Small facade for App: `Parse`, `Short`, `Describe(effect, full)`, `HasBonus(effect)`, `Resource(effect)`. |

Dependency direction: Lex <- Rules <- Parser <- Effect -> Format; App/Groups/UI use Effect. The parser
knows nothing about UI, App, options or WoW. Format never reads raw text patterns.

## 3. Pipeline

1. `Expand`: `N |4a:b;` -> `a` when N is 1, else `b` (other `|4a:b;` -> `b`); strip `|cAARRGGBB` and
   `|r`; NBSP -> space.
2. `Sentences`: split on line breaks, then on `[.!?]+` followed by whitespace (so "61.2" and "5%." are
   safe); the rest of a line is the last sentence ("(1 Sec Cooldown)"). Each sentence: whitespace
   collapsed, trimmed; `clean` has no end punctuation, `raw` keeps it. Empty sentences are skipped.
   One pass with `string.find` from a position: linear.
3. For each sentence: key = first word, lower case (or the first char, e.g. "("). Try the rules indexed
   under that key, then the generic rules. First rule whose pattern matches and whose `apply` returns
   true wins. A rule may hand a rest back for another pass (the "drunk to boot" rule strips its clause
   and re-dispatches "Increases Stamina by 10 for 15 min"). No rule -> `other`.
4. Partial checks (section 6).
5. Cache (section 7).

## 4. Rules (in `EffectRules.lua`)

| Rule | Pattern (on the clean sentence) | Result |
|---|---|---|
| restoreOver | `Restores <list> over N <unit>` | restores, timing over |
| restorePerSecond | `Restores <list> per second for N <unit>` (list items like "2% of your health") | timing per_second |
| restoreInstant | `Restores <list>` (ranges) | timing instant |
| instantHeal | `Instantly heals N damage` | health instant |
| instantRestore | `Instantly restores <list>` | instant (energy) |
| healsOver | `Heals N damage over N <unit>[, flavour]` | health over; flavour -> other |
| alsoRegen | `Also restores N Mana/health every 5 seconds for N <unit>` (Era) | buff manaRegen/healthRegen, needs restore |
| alsoRestore | `Also restores <list> over N <unit>` | restores, needs restore |
| seated | `Must remain seated while (eating|drinking)` | seated, needs restore |
| wellFed | `[If you spend at least N sec(onds) eating[,]] you will become <state> and gain <buff list> for N <unit>` (generic: also matches the bare "you will become ..." clause) | buffs trigger well_fed, needs restore |
| xpKills | `Additionally, experience gained from kills is increased by N%` | xp, needs buff |
| xpIncrease | `Increases experience gained from <src> by N% for N <unit>` | xp with duration |
| statChange | `[Also ]Increases/Improves <change>[, but| and decreases <change>] for N <unit>` or `... when consumed` | buffs trigger use (sign, ranges, "up to", %); "Also" form needs restore |
| drunk | `<rest> and gets you drunk to boot` (generic) | drunk, rest re-dispatched |
| alcohol | `A[n] <strength> alcoholic beverage` | alcohol |
| proc | `Occasionally <text> for the next N <unit>` | procs |
| cooldown | `(N <unit> Cooldown)` | cooldown seconds |
| usableIn | `Usable only inside <zone>` | usableIn |
| feast | `Serve a delicious feast that lasts for N <unit> and serves up to N players` | feast, needs restore |
| foodHeader | `Food` (feast section title) | nothing, needs restore |

Lists: split on ", and " / ", " / " and " (", " only with a space after it, so "1,125" stays whole).
An item without a number shares the amount and group of the item before it ("12 Stamina and Spirit",
"1313 to 2188 health and mana"). Item = `[N | N% | N to N] <words>`; buff words may end in
"while in <zone>"; "<Name> skill/Skill" -> skill. Unknown words make the whole rule fail, so the
sentence goes to `other` instead of being half read. Case variants seen in data ("Well Fed",
"Mana", "Skill", "spirit") are matched case-insensitively through lower-case lookup tables.

Adding a rule = one table entry with keys, pattern, apply (and needs if it is an "add-on" sentence).

## 5. Formatter (`EffectFormat.lua`)

Labels live only here (short / long):

- resources: health HP / health, mana MP / mana, energy Energy / energy.
- stats: stamina Sta / Stamina, spirit Spi, strength Str, agility Agi, intellect Int, attackPower AP /
  Attack Power, spellDamage SP / Spell Damage, healingPower Heal / Healing Power, critChance Crit /
  critical strike chance, hitChance Hit, defense Def / Defense, movementSpeed Speed / movement speed,
  manaRegen MP5 / mana per 5 sec, healthRegen HP5, health Health, skill -> the skill name.

`Summary(effect, style)` parts, joined with " · " (today's style):
- each restore: over: "875 HP (32/s)" (rounded total, rate per second); instant: "30 HP"; range:
  "875-1125 HP"; per_second percent: "50% HP (2%/s)"; percent over: "100% HP (5%/s)". Long: same
  numbers, long resource words ("875 health (32/s)").
- buffs: one part; a group joins with "/" ("+12 Sta/Spi"), groups with ", " ("+25 Agi, +10 Sta");
  "-5 Sta" for a minus; "+1% Crit"; "+15% Speed (Westfall)"; "+5 Fishing"; no amount: "+Sta/Spi".
  Long: "+1 Stamina", "+15% movement speed in Westfall".
- xp: "+5% XP" (long "+5% experience").
- procs: the proc text with a capital and the duration: "Belch flame at enemies struck in melee (10 min)".
- nil when none of the above exist (Effect.Describe then shows the text in full, like today).

`Full(effect)` = `effect.text` (client codes expanded). The "Show full effect text" option uses it.

## 6. Partial-load detection

The client builds the Use text from parts; a part whose data is not loaded yet is empty, leaving
holes. Observed: empty first part (`Use:  If you spend…`), empty last part (trailing space),
empty restore line in a feast (` Food\n (5 Min Cooldown)`). Checks, first match is the reason:

1. `empty`: no text or only whitespace.
2. `leading-space`: text starts with whitespace. (`Items.EffectText` now strips only the one space
   after "Use:", so a hole at the start stays visible.)
3. `trailing-space`: text ends with whitespace (no fully loaded text does).
4. `gap`: two spaces inside a sentence (a non-space, non-stop character followed by two spaces).
   Loaded texts have double spaces only after a full stop.
5. `missing-restore`: a sentence whose rule `needs = "restore"` (seated, well fed, "Also …", feast,
   Food title) but no restore was found.
6. `missing-buff`: a `needs = "buff"` sentence (the "Additionally, experience…" XP line) but no buff.

The flag is conservative: every fully loaded client text is pinned as not partial.

App: an entry with no text or a partial effect sets `App.waiting = true` and gets no detail, no
bonus, no resource (the open list refreshes on GET_ITEM_INFO_RECEIVED). Its kind comes from what
was parsed.

## 7. Cache and performance

- `EffectParser.Parse` keeps `cache[text] = result` for non-partial results. Partial results are never
  cached (the next call sees the loaded text). The cache is cleared when it passes 2000 entries
  (bags hold far fewer distinct texts; this only bounds memory).
- All patterns are constant strings built once at file load. Rules are indexed by first word, so a
  sentence tries 1-3 rules plus 2 generic ones. Sentence splitting is a single pass.
- App parses each entry once per refresh (today: up to 4 parses per entry).
- `scripts/bench-effect.lua`: parse 16 typical texts N times, cached and uncached. Host Lua 5.1,
  2026-12-13: about 34 us per text uncached, 0.14 us cached, 2.6 us cached + short summary. The old
  Effect.lua took about 49 us per entry on every refresh (it parsed each text up to four times).

## 8. App / Groups / ListRow / UI changes

- `App.Entries`: `effect = text and Effect.Parse(text)`; waiting if nil or partial; `detail =
  Effect.Describe(effect, full)`, `bonus = Effect.HasBonus(effect)`, `resource =
  Effect.Resource(effect)`, `kind = Groups.Kind(effect)`.
- `Effect.HasBonus(effect)`: a buff with sign +1, an xp bonus, or a proc.
- `Effect.Resource(effect)`: nil with a bonus; else "health"/"mana"/"both" from the restores.
- `Groups.Kind(effect)`: the seated clause decides ("while drinking" -> drink, "while eating" ->
  food; Green Tea Leaf heals and restores mana but is a drink); without it, "drink" when it restores
  mana and no health; else "food".
- `ListRow`: no change (it still reads `detail`, `bonus`, `resource`).
- `EditModeAnchor.SAMPLES`: details from the real client texts (12217, 8766, 8952, 2680, 159, 4540),
  checked by a test that runs the client texts through the parser and formatter.

## 9. Old API migration

| Old | New |
|---|---|
| `Effect.Parse(text)` -> `{ health, mana, seconds, buff, xp }` | `Effect.Parse(text)` -> Effect (section 1) |
| `Effect.Short(effect)` | same name, takes the new Effect (via EffectFormat) |
| `Effect.Describe(text, full)` | `Effect.Describe(effect, full)` |
| `Effect.HasBonus(text)` / `Effect.Resource(text)` | take the parsed effect |
| `Groups.Kind({ health, mana })` | `Groups.Kind(effect)` |

`tests/core/effect_spec.lua` and the Kind case in `tests/core/groups_spec.lua` are adapted to the new
signatures (same texts, same expected strings). Pinned `food_wheel_spec.lua` is not touched and must
still pass.

## 10. Tests

- NEW pinned `tests/pinned/effect_client_texts_spec.lua`: its own fixtures = every client export text
  (the "..." ones rebuilt from the stated template, marked as such) and the three partial texts;
  pins the whole structured result (all fields but `text`) and the partial reason.
- `tests/core/effect_lex_spec.lua`: Expand, Sentences, Number, Seconds, Amount, Items.
- `tests/core/effect_rules_spec.lua`: each rule with research cases (Era decimals, "Well Fed",
  "refreshed", percent buffs, zone, skills, ranges, shared amounts, negative stats, "up to", "when
  consumed", hour durations, alcohol, Wowhead single and triple spaces, unknown text -> other).
- `tests/core/effect_parser_spec.lua`: partial checks, cache (same table back; partial not cached).
- `tests/core/effect_format_spec.lua`: short and long output; labels changed at run time do not change
  Parse output.
- `tests/app_spec.lua`: new case: a partial text keeps the entry waiting and the open list refreshes
  to the full summary.
- `tests/ui/edit_mode_samples_spec.lua`: sample details equal the formatter output for the client texts.

## 11. Steps (one commit each)

1. PLAN.md.
2. EffectLex + tests.
3. EffectRules + EffectParser + rules tests + pinned client spec.
4. EffectFormat + Effect facade + migrate App/Groups/adapter + adapted tests.
5. Edit Mode samples + test.
6. Benchmark script, cleanup.
