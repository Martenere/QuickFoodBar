-- enUS food effect texts: the reference language pack, and the fallback for clients whose language
-- has no pack. Pure Lua: no WoW API. A new language copies this file: the same word fields, and
-- sentences that use the kinds of EffectRules. Only the client's language is built (EffectRules.For).
local _, ns = ...

local Languages = ns.EffectLanguages

Languages.Register("enUS", function()
	local words = {
		thousands = ",", decimal = ".", -- "1,125.5"
		seconds = {
			sec = 1, secs = 1, second = 1, seconds = 1, s = 1,
			min = 60, mins = 60, minute = 60, minutes = 60,
			hour = 3600, hours = 3600, hr = 3600, hrs = 3600,
		},
		resources = { health = "health", mana = "mana", energy = "energy", rage = "rage" },
		-- Stat words (lower case, without the stat prefix) -> canonical key.
		stats = {
			stamina = "stamina", spirit = "spirit", strength = "strength", agility = "agility",
			intellect = "intellect", intelligence = "intellect", health = "health", defense = "defense", armor = "armor",
			["attack power"] = "attackPower",
			["spell damage"] = "spellDamage", ["damage done from spells"] = "spellDamage",
			["healing power"] = "healingPower", ["healing done by magical spells"] = "healingPower",
			["critical strike chance"] = "critChance",
			["chance to hit"] = "hitChance", ["chance to hit with attacks"] = "hitChance",
			["movement speed"] = "movementSpeed",
			["mana every 5 seconds"] = "manaRegen", ["health every 5 seconds"] = "healthRegen",
		},
		statPrefix = "^[Yy]our ", -- dropped before a stat: "your Intellect"
		skill = "^(.-) [Ss]kill$", -- "Fishing Skill" -> the skill "Fishing"
		listJoiners = { ", and ", " and " }, -- become ", " before a list is split
		range = " to ", -- "875 to 1,125"
		upTo = "up to ", -- "by up to 23"
		percentOf = "^of your ", -- "2% of your health": dropped before the resource
		zone = "^(.-) while in (.+)$", -- "15% movement speed while in Westfall" -> stat words, zone
		change = "^(%a+) (.+) by (.+)$", -- one stat change: verb, stat words, amount
		contrast = ", but ", -- joins changes: "…, but decreases your spirit by 4"
		signs = { increases = 1, improves = 1, decreases = -1, reduces = -1 }, -- change verbs
		seated = { eating = "eating", drinking = "drinking" },
		wellFedPrefix = "^If you spend at least {NUM} %a+ %a+,? $",
	}

	local sentences = {
		-- Restores
		{ name = "restorePerSecond", kind = "restorePerSecond", keys = { "restores" },
			pattern = "^Restores (.+) per second for ({NUM}) (%a+)$" },
		{ name = "restoreOver", kind = "restoreOver", keys = { "restores" }, pattern = "^Restores (.+) over ({NUM}) (%a+)$" },
		{ name = "restoreInstant", kind = "restoreInstant", keys = { "restores" }, pattern = "^Restores (.+)$" },
		{ name = "instantRestore", kind = "restoreInstant", keys = { "instantly" }, pattern = "^Instantly restores (.+)$" },
		{ name = "instantHeal", kind = "healInstant", keys = { "instantly" }, pattern = "^Instantly heals ({NUM}) damage$" },
		{ name = "healsOver", kind = "healOver", keys = { "heals" },
			pattern = "^Heals ({NUM}) damage over ({NUM}) (%a+)(.*)$" },
		{ name = "alsoRegen", kind = "regenBuff", keys = { "also" }, needs = "restore",
			pattern = "^Also restores ({NUM} %a+ every 5 seconds) for ({NUM}) (%a+)$" },
		{ name = "alsoRestore", kind = "restoreOver", keys = { "also" }, needs = "restore",
			pattern = "^Also restores (.+) over ({NUM}) (%a+)$" },
		{ name = "seated", kind = "seated", keys = { "must" }, needs = "restore", pattern = "^Must remain seated while (%a+)$" },

		-- Buffs
		-- Also: "10 seconds", no comma, "Well Fed", "refreshed", and the bare "you will become … " clause.
		{ name = "wellFed", kind = "wellFed", needs = "restore",
			pattern = "^(.-)[Yy]ou will become .- and gain (.+) for ({NUM}) (%a+)$" },
		{ name = "xpIncrease", kind = "xpIncrease", keys = { "increases" },
			pattern = "^Increases experience gained from (.-) by ({NUM})%% for ({NUM}) (%a+)$" },
		-- "Increases Stamina by 10 for 15 min", "Increases Spirit by 25, but decreases Intelligence by 5
		-- for 15 min", "Improves your chance to hit with attacks by 2% for 1 hour".
		{ name = "statChange", kind = "statChange", keys = { "increases", "improves" }, pattern = "^(.+) for ({NUM}) (%a+)$" },
		-- "This weak beer increases your Spirit by 1 and decreases your Stamina by 1 for 10 min".
		{ name = "itemStatChange", kind = "statChange", keys = { "this" }, pattern = "^This .- (increases .+) for ({NUM}) (%a+)$" },
		{ name = "statPermanent", kind = "statChange", keys = { "increases", "improves" }, pattern = "^(.+) when consumed$" },
		{ name = "alsoIncreases", kind = "statChange", keys = { "also" }, needs = "restore",
			pattern = "^Also (.+) for ({NUM}) (%a+)$" },
		{ name = "xpKills", kind = "xpKills", keys = { "additionally" }, needs = "buff",
			pattern = "^Additionally, experience gained from kills is increased by ({NUM})%%$" },

		-- Other parts
		{ name = "drunk", kind = "drunk", pattern = "^(.+) and gets you drunk to boot$" },
		{ name = "alcohol", kind = "alcohol", keys = { "a", "an" }, pattern = "^An? (.-) ?alcoholic beverage$" },
		{ name = "proc", kind = "proc", keys = { "occasionally" }, pattern = "^Occasionally (.+) for the next ({NUM}) (%a+)$" },
		{ name = "cooldown", kind = "cooldown", keys = { "(" }, pattern = "^%(({NUM}) (%a+) [Cc]ooldown%)$" },
		{ name = "usableIn", kind = "usableIn", keys = { "usable" }, pattern = "^Usable only inside (.+)$" },
		{ name = "feast", kind = "feast", keys = { "serve" }, needs = "restore",
			pattern = "^Serve a delicious feast that lasts for ({NUM}) (%a+) and serves up to ({NUM}) players$" },
		-- The "Food" title line of a feast; the restore line follows it.
		{ name = "foodTitle", kind = "known", keys = { "food" }, needs = "restore", pattern = "^Food$" },
	}

	return { words = words, sentences = sentences }
end)

