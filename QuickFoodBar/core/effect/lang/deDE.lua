-- deDE food effect texts. Pure Lua: no WoW API. See lang/enUS.lua for every field; the kinds are in
-- EffectRules. Built only on a German client. Checked against the English texts of every food and
-- drink item (tests/core/effect/effect_live_spec.lua).
--
-- German puts the time first ("Stellt im Verlauf von 18 Sek. 72 Punkt(e) Gesundheit wieder her",
-- "Erhöht Ausdauer 15 Min. lang um 5"): sentences reorder their captures with `order`, and rewrite
-- rules move "N Min. lang" to the end of stat changes. "Sek.", "Min." and "Std." do not end a sentence.
local _, ns = ...

local Languages = ns.EffectLanguages

Languages.Register("deDE", function()
	local words = {
		thousands = ".", decimal = ",", -- "1.125,5"
		seconds = {
			sek = 1, ["sek."] = 1, sekunde = 1, sekunden = 1,
			min = 60, ["min."] = 60, minute = 60, minuten = 60,
			std = 3600, ["std."] = 3600, stunde = 3600, stunden = 3600,
			sec = 1, -- a few texts are still English
		},
		abbreviations = { "sek.", "min.", "std." },
		resources = {
			gesundheit = "health", mana = "mana", manas = "mana", energie = "energy", wut = "rage",
			health = "health", -- English texts
		},
		stats = {
			ausdauer = "stamina", willenskraft = "spirit", ["stärke"] = "strength", beweglichkeit = "agility",
			intelligenz = "intellect", gesundheit = "health", verteidigung = "defense", ["rüstung"] = "armor",
			angriffskraft = "attackPower", zauberschaden = "spellDamage", heilkraft = "healingPower",
			["kritische trefferchance"] = "critChance", trefferchance = "hitChance",
			bewegungsgeschwindigkeit = "movementSpeed",
			["mana every 5 seconds"] = "manaRegen", ["health every 5 seconds"] = "healthRegen", -- English texts
		},
		statPrefix = "^[Ee]ure[nrs]? ", -- "Eure Intelligenz"
		skill = "^(.-)fertigkeit$", -- "Angelfertigkeit" -> the skill "Angel"
		listJoiners = { " und " },
		range = " bis ", -- "875 bis 1.125"
		upTo = "bis zu ",
		percentOf = "^Eue?re[rs] ", -- "2% Euerer Gesundheit", "Eures Manas"
		zone = "^(.-) während Ihr Euch in (.+) befindet$",
		change = "^(%S+) (.+) um (.+)$", -- "Erhöht Eure Ausdauer um 5"
		contrast = ", jedoch ", -- not used: the rewrite below joins with "und"
		signs = { ["erhöht"] = 1, verbessert = 1, verringert = -1, senkt = -1 },
		seated = { essen = "eating", trinken = "drinking", eating = "eating", drinking = "drinking" },
		wellFedPrefix = {
			"^Wenn Ihr mindestens {NUM} %S+ mit %S+ verbringt, $",
			"^Wenn Ihr mindestens {NUM} %S+ lang mit %S+ verbringt, $",
			"^If you spend at least {NUM} %a+ %a+,? $", -- English texts
		},
		rewrite = {
			{ "Punkt%(e%) ", "" }, { "Punkte ", "" }, { "insgesamt ", "" },
			{ "({NUM})& ", "%1%% " }, -- "100& Mana": a typo in the client
			{ "(%S), während Ihr Euch in ", "%1 während Ihr Euch in " }, -- no list split before the zone
			{ ", verringert jedoch ", " und verringert " },
			{ " auch um ", " um " },
			-- "Ausdauer 15 Min. lang um 5" -> "Ausdauer um 5 für 15 Min."
			{ "({NUM}) (%S+) lang um ({NUM})", "um %3 für %1 %2" },
			{ "({NUM}) (%S+) lang (Eure %S+) um ({NUM})", "%3 um %4 für %1 %2" },
			{ "für ({NUM}) (%S+) um ({NUM})", "um %3 für %1 %2" },
			{ "^Erhöht bei Verzehr die (.+)$", "Erhöht %1 bei Verzehr" },
			-- "Spuckt für die nächsten 10 Min. gelegentlich Flammen …" -> "Spuckt gelegentlich Flammen … für die nächsten 10 Min."
			{ "^(%S+) für die nächsten ({NUM}) (%S+) gelegentlich (.+)$", "%1 gelegentlich %4 für die nächsten %2 %3" },
			-- "werdet Ihr satt und Eure Ausdauer und Willenskraft wird 15 Min. lang erhöht"
			{ "werdet Ihr satt und Eure (.+) wird ({NUM}) (%S+) lang erhöht$", "werdet Ihr satt und erhaltet %2 %3 lang %1" },
			{ "^(Restores %S+) of your ", "%1 Eurer " }, { "^(Restores .-) and ", "%1 und " }, -- English texts
		},
	}

	local sentences = {
		-- Restores
		{ name = "restoreOverEachSecond", kind = "restorePerSecond", keys = { "stellt" }, order = { 3, 1, 2 },
			pattern = "^Stellt über ({NUM}) (%S+) jede Sekunde (.+) wieder her$" },
		{ name = "restoreForEachSecond", kind = "restorePerSecond", keys = { "stellt" }, order = { 3, 1, 2 },
			pattern = "^Stellt ({NUM}) (%S+) lang jede Sekunde (.+) wieder her$" },
		{ name = "restoreOver", kind = "restoreOver", keys = { "stellt" }, order = { 3, 1, 2 },
			pattern = "^Stellt im Verlauf von ({NUM}) (%S+) (.+) wieder her$" },
		{ name = "restoreFor", kind = "restoreOver", keys = { "stellt" }, order = { 3, 1, 2 },
			pattern = "^Stellt ({NUM}) (%S+) lang (.+) wieder her$" },
		{ name = "instantRestore", kind = "restoreInstant", keys = { "stellt" }, pattern = "^Stellt sofort (.+) wieder her$" },
		{ name = "restoreInstant", kind = "restoreInstant", keys = { "stellt" }, pattern = "^Stellt (.+) wieder her$" },
		{ name = "instantHeal", kind = "healInstant", keys = { "heilt" }, pattern = "^Heilt sofort ({NUM}) Schaden$" },
		{ name = "healsFor", kind = "healOver", keys = { "heilt" }, order = { 3, 1, 2, 4 },
			pattern = "^Heilt ({NUM}) (%S+) lang ({NUM}) Schaden(.*)$" },
		{ name = "seated", kind = "seated", keys = { "ihr" }, needs = "restore", pattern = "^Ihr müsst beim (%S+) sitzen bleiben$" },

		-- Buffs
		{ name = "wellFed", kind = "wellFed", keys = { "wenn" }, needs = "restore", order = { 1, 4, 2, 3 },
			pattern = "^(.-)werdet Ihr satt und erhaltet ({NUM}) (%S+) lang (.+)$" },
		{ name = "xpKills", kind = "xpKills", keys = { "außerdem" }, needs = "buff",
			pattern = "^Außerdem wird die durch Siege erhaltene Erfahrung um ({NUM})%% erhöht$" },
		-- After the rewrites: "Erhöht Eure Intelligenz um 4 und verringert Eure Ausdauer um 5 für 5 Min."
		{ name = "statChange", kind = "statChange", keys = { "erhöht", "verbessert", "verringert" },
			pattern = "^(.+) für ({NUM}) (%S+)$" },
		{ name = "statPermanent", kind = "statChange", keys = { "erhöht" }, pattern = "^(.+) bei Verzehr$" },
		-- "Dieses schwache Bier erhöht Eure Willenskraft um 1 und verringert …"
		{ name = "itemStatChange", kind = "statChange", keys = { "dieses", "diese", "dieser" },
			pattern = "^Diese[rs]? .- (erhöht .+) für ({NUM}) (%S+)$" },

		-- Other parts
		{ name = "drunk", kind = "drunk", pattern = "^(.+) und macht Euch ziemlich betrunken$" },
		{ name = "drunkFull", kind = "drunk", pattern = "^(.+) und füllt Euch bis oben hin ab$" },
		{ name = "alcohol", kind = "alcohol", keys = { "ein", "eine" }, pattern = "^Eine? (.-) ?alkoholisches Getränk$" },
		{ name = "proc", kind = "proc", pattern = "^(.+) für die nächsten ({NUM}) (%S+)$" },
		{ name = "cooldown", kind = "cooldown", keys = { "(" }, pattern = "^%(({NUM}) (%S+) Abklingzeit%)$" },
		{ name = "usableIn", kind = "usableIn", keys = { "nur" }, pattern = "^Nur i[mn] (.+) benutzbar$" },
		{ name = "feast", kind = "feast", keys = { "serviert" }, needs = "restore",
			pattern = "^Serviert ein .- Festmahl, das ({NUM}) (%S+) lang bestehen bleibt und bis zu ({NUM}) %S+ verköstigen kann$" },
		-- The "Essen" title line of a feast; the restore line follows it.
		{ name = "foodTitle", kind = "known", keys = { "essen" }, needs = "restore", pattern = "^Essen$" },

		-- Texts the client still has in English (with German units and numbers)
		{ name = "englishRestorePerSecond", kind = "restorePerSecond", keys = { "restores" },
			pattern = "^Restores (.+) per second for ({NUM}) (%S+)$" },
		{ name = "englishRestoreOver", kind = "restoreOver", keys = { "restores" },
			pattern = "^Restores (.+) over ({NUM}) (%S+)$" },
		{ name = "englishWellFed", kind = "wellFed", keys = { "if" }, needs = "restore",
			pattern = "^(.-)[Yy]ou will become .- and gain (.+) for ({NUM}) (%S+)$" },
		{ name = "englishSeated", kind = "seated", keys = { "must" }, needs = "restore", pattern = "^Must remain seated while (%a+)$" },
	}

	return { words = words, sentences = sentences }
end)

-- Labels for the list, with the keys of EffectFormat.LABELS. Short: the abbreviations German players
-- use (LP Lebenspunkte, EP Erfahrungspunkte); long: the client's own stat names.
Languages.RegisterLabels("deDE", {
	short = {
		health = "LP", mana = "Mana", energy = "Energie", rage = "Wut",
		stamina = "Ausd", spirit = "Wil", strength = "Stä", agility = "Bew", intellect = "Int",
		attackPower = "AK", spellDamage = "ZS", healingPower = "Heil", critChance = "Krit", hitChance = "Treffer",
		defense = "Vert", armor = "Rüst", movementSpeed = "Tempo", manaRegen = "MP5", healthRegen = "LP5",
		statHealth = "LP", skill = "fertigkeit", xp = "EP",
	},
	long = {
		health = "Gesundheit", mana = "Mana", energy = "Energie", rage = "Wut",
		stamina = "Ausdauer", spirit = "Willenskraft", strength = "Stärke", agility = "Beweglichkeit",
		intellect = "Intelligenz", attackPower = "Angriffskraft", spellDamage = "Zauberschaden",
		healingPower = "Heilkraft", critChance = "kritische Trefferchance", hitChance = "Trefferchance",
		defense = "Verteidigung", armor = "Rüstung", movementSpeed = "Bewegungsgeschwindigkeit",
		manaRegen = "Mana alle 5 Sek.", healthRegen = "Gesundheit alle 5 Sek.", statHealth = "Gesundheit",
		skill = "fertigkeit", xp = "Erfahrung",
	},
	names = {
		Fishing = "Angel", Herbalism = "Kräuterkunde", Westfall = "Westfall", Hyjal = "Hyjal",
		["belch flame at enemies struck in melee"] = "Spuckt gelegentlich Flammen gegen Feinde, die im Nahkampf getroffen wurden",
	},
	words = { sec = " Sek.", min = " Min.", hour = " Std.", hours = " Std.", inZone = " in " },
})
