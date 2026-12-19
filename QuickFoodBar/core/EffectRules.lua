-- Sentence rules of food effect texts. Pure Lua: no WoW API; knows nothing about display.
--
-- Two halves:
--   Kinds (shared by every language): what a sentence means. A kind turns the captures of a sentence
--   into the neutral effect table (restores, buffs, xp, ...).
--   Language packs (one per client language): the words (see EffectLex) and the sentences, each a
--   pattern that names its kind. enUS, the reference language, is at the end of this file; other
--   languages register the same way in EffectLanguages.
--
-- A sentence: { name, kind, keys, pattern, needs }.
--   kind:    the key of a kind below; its captures must come in the order the kind takes them.
--   keys:    first words (lower case) a matching sentence starts with, or "(" for "(5 Min Cooldown)".
--            No keys: the rule is tried on every sentence, after the keyed ones.
--   pattern: anchored Lua pattern, matched against the sentence without its end punctuation.
--            "{NUM}" stands for a number in the language's format (no capture: write "({NUM})").
--   needs:   "restore" or "buff": the sentence only comes next to that part ("Must remain seated",
--            "Additionally, …"). The parser flags a text without it as partly loaded.
-- A kind's apply(effect, ...captures) fills in the effect and returns true; returns false when the
-- captures make no sense (the next rule is tried; leave the effect untouched then); or returns a
-- string: the sentence is handled and that rest is matched again.
--
-- Rules.For(locale) builds a language's rules once, on first use. Rules.list, byKey and generic are
-- the reference language's.
local _, ns = ...

local Languages = ns.EffectLanguages

local Rules = { kinds = {}, built = {} }
ns.EffectRules = Rules

local Kinds = Rules.kinds

local function Append(list, items)
	for _, item in ipairs(items) do list[#list + 1] = item end
end

-- Helpers bound to one language's lexer, for the kinds.
local function Helpers(lex)
	local words = lex.words
	local h = { lex = lex, Duration = lex.Seconds }

	-- "2,451 health and 4,240 mana" -> restores, or nil when a word is not a resource.
	-- An item without a number shares the one before it ("1313 to 2188 health and mana").
	function h.Restores(list, timing, seconds)
		local out = {}
		for _, item in ipairs(lex.Items(list)) do
			local amount, text = lex.Amount(item)
			local resource = lex.Resource((text:gsub(words.percentOf, "")))
			if not resource then return nil end
			local previous = out[#out]
			if amount.amount == nil then
				if not previous then return nil end
				amount = { amount = previous.amount or previous.percent, max = previous.max, percent = previous.percent and true }
			end
			local restore = { resource = resource, timing = timing, seconds = seconds, max = amount.max }
			if amount.percent then restore.percent = amount.amount else restore.amount = amount.amount end
			out[#out + 1] = restore
		end
		return out
	end

	-- "25 Agility and 10 Stamina", "12 Stamina and Spirit", "15% movement speed while in Westfall"
	-- -> buffs with `fields` copied in, or nil when a word is not a stat. An item without a number
	-- joins the group (and amount) of the item before it.
	function h.Buffs(effect, list, fields)
		local out = {}
		local group = effect.groups or 0
		for _, item in ipairs(lex.Items(list)) do
			local amount, text = lex.Amount(item)
			local statWords, zone = text:match(words.zone)
			if statWords then text = statWords end
			local stat, unit, skill = lex.Stat(text)
			if not stat then return nil end
			local previous = out[#out]
			local buff = { stat = stat, skill = skill, zone = zone, sign = 1 }
			if amount.amount == nil and previous then
				buff.amount, buff.max, buff.group = previous.amount, previous.max, previous.group
				unit = unit or (previous.unit ~= "per5" and previous.unit) or nil
			else
				group = group + 1
				buff.amount, buff.max, buff.group = amount.amount, amount.max, group
				if amount.percent then unit = "percent" end
			end
			buff.unit = unit or "flat"
			for k, v in pairs(fields) do buff[k] = v end
			out[#out + 1] = buff
		end
		effect.groups = group
		return out
	end

	-- "Increases your Intellect by 4 and decreases your Stamina by 5" -> buffs, or nil.
	-- "Increases damage done from spells by up to 23", "Improves your chance to hit by 2%",
	-- "Increases your health by 23 to 37, but decreases your spirit by 4".
	function h.Changes(effect, head, fields)
		local out = {}
		local group = effect.groups or 0
		for _, clause in ipairs(lex.Items((head:gsub(words.contrast, ", ")))) do
			local verb, text, by = clause:match(words.change)
			local sign = verb and words.signs[verb:lower()]
			if not sign then return nil end
			local amount, rest = lex.Amount(by)
			if amount.amount == nil or rest ~= "" then return nil end
			local stat, unit, skill = lex.Stat(text)
			if not stat then return nil end
			group = group + 1
			local buff = { stat = stat, skill = skill, sign = sign, amount = amount.amount, max = amount.max, group = group,
				unit = amount.percent and "percent" or unit or "flat" }
			for k, v in pairs(fields) do buff[k] = v end
			out[#out + 1] = buff
		end
		effect.groups = group
		return out
	end

	return h
end

-- Kinds: name -> function(h) returning apply(effect, ...captures). -----------------------------------

-- Restores

-- (list, n, unit): "Restores 2% of your health per second for 25 sec".
function Kinds.restorePerSecond(h)
	return function(effect, list, n, unit)
		local seconds = h.Duration(n, unit)
		local restores = seconds and h.Restores(list, "per_second", seconds)
		if not restores then return false end
		Append(effect.restores, restores)
		return true
	end
end

-- (list, n, unit): "Restores 72 health over 18 sec".
function Kinds.restoreOver(h)
	return function(effect, list, n, unit)
		local seconds = h.Duration(n, unit)
		local restores = seconds and h.Restores(list, "over", seconds)
		if not restores then return false end
		Append(effect.restores, restores)
		return true
	end
end

-- (list): "Restores 875 to 1,125 health".
function Kinds.restoreInstant(h)
	return function(effect, list)
		local restores = h.Restores(list, "instant")
		if not restores then return false end
		Append(effect.restores, restores)
		return true
	end
end

-- (n): "Instantly heals 30 damage".
function Kinds.healInstant(h)
	return function(effect, n)
		Append(effect.restores, { { resource = "health", amount = h.lex.Number(n), timing = "instant" } })
		return true
	end
end

-- (n, d, unit, tail): "Heals 283 damage over 21 sec, assuming you don't bite down on a poison sac".
-- The tail goes to `other`.
function Kinds.healOver(h)
	return function(effect, n, d, unit, tail)
		local seconds = h.Duration(d, unit)
		if not seconds then return false end
		Append(effect.restores, { { resource = "health", amount = h.lex.Number(n), timing = "over", seconds = seconds } })
		tail = tail:gsub("^,? *", "")
		if tail ~= "" then table.insert(effect.other, tail) end
		return true
	end
end

-- (list, n, unit): Era "Also restores 8 Mana every 5 seconds for 10 min" is a buff, not a restore.
function Kinds.regenBuff(h)
	return function(effect, list, n, unit)
		local buffs = h.Buffs(effect, list, { trigger = "use", seconds = h.Duration(n, unit) })
		if not buffs then return false end
		Append(effect.buffs, buffs)
		return true
	end
end

-- (activity): "Must remain seated while eating". The language's `seated` words map the activity to
-- "eating" or "drinking"; other words are kept in lower case.
function Kinds.seated(h)
	local seated = h.lex.words.seated
	return function(effect, activity)
		local word = activity:lower()
		effect.seated = seated[word] or word
		return true
	end
end

-- Buffs

-- (prefix, list, n, unit): "If you spend at least 10 sec eating, you will become well fed and gain
-- 1 Agility for 15 min". The prefix must be empty or match the language's `wellFedPrefix`.
function Kinds.wellFed(h)
	local prefixPattern = h.lex.Pattern(h.lex.words.wellFedPrefix)
	return function(effect, prefix, list, n, unit)
		if prefix ~= "" and not prefix:match(prefixPattern) then return false end
		local seconds = h.Duration(n, unit)
		local buffs = seconds and h.Buffs(effect, list, { trigger = "well_fed", seconds = seconds })
		if not buffs then return false end
		Append(effect.buffs, buffs)
		return true
	end
end

-- (head, n, unit) or (head): stat changes for a time, or for good when there is no time.
-- "Increases Stamina by 10 for 15 min", "Increases Stamina by 25 when consumed".
function Kinds.statChange(h)
	return function(effect, head, n, unit)
		local seconds = n and h.Duration(n, unit)
		if n and not seconds then return false end
		local buffs = h.Changes(effect, head, { trigger = "use", seconds = seconds, permanent = not n or nil })
		if not buffs then return false end
		Append(effect.buffs, buffs)
		return true
	end
end

-- (source, percent, n, unit): "Increases experience gained from kills by 5% for 1 hour".
function Kinds.xpIncrease(h)
	return function(effect, source, percent, n, unit)
		effect.xp = { percent = h.lex.Number(percent), source = source, seconds = h.Duration(n, unit) }
		return true
	end
end

-- (percent): "Additionally, experience gained from kills is increased by 5%".
function Kinds.xpKills(h)
	return function(effect, percent)
		effect.xp = { percent = h.lex.Number(percent), source = "kills" }
		return true
	end
end

-- Other parts

-- (rest): "… and gets you drunk to boot" -> drunk, then the rest is matched again.
function Kinds.drunk()
	return function(effect, rest)
		effect.drunk = true
		return rest
	end
end

-- (strength): "A strong alcoholic beverage".
function Kinds.alcohol()
	return function(effect, strength)
		effect.alcohol = strength
		return true
	end
end

-- (action, n, unit): "Occasionally belch flame at enemies struck in melee for the next 10 min".
function Kinds.proc(h)
	return function(effect, action, n, unit)
		local seconds = h.Duration(n, unit)
		if not seconds then return false end
		table.insert(effect.procs, { action = action, seconds = seconds })
		return true
	end
end

-- (n, unit): "(5 Min Cooldown)".
function Kinds.cooldown(h)
	return function(effect, n, unit)
		effect.cooldown = h.Duration(n, unit)
		return effect.cooldown ~= nil
	end
end

-- (zone): "Usable only inside Arathi Basin".
function Kinds.usableIn()
	return function(effect, zone)
		effect.usableIn = zone
		return true
	end
end

-- (n, unit, players): "Serve a delicious feast that lasts for 3 min and serves up to 40 players".
function Kinds.feast(h)
	return function(effect, n, unit, players)
		effect.feast = { seconds = h.Duration(n, unit), players = h.lex.Number(players) }
		return true
	end
end

-- (): a line that only needs to be recognised, like the "Food" title of a feast.
function Kinds.known()
	return function() return true end
end

-- Building a language ------------------------------------------------------------------------------

-- { list, byKey, generic, lex } of a pack { words, sentences }.
function Rules.Build(pack)
	local lex = ns.EffectLex.New(pack.words)
	local h = Helpers(lex)
	local built = { list = {}, byKey = {}, generic = {}, lex = lex }
	for _, sentence in ipairs(pack.sentences) do
		local kind = assert(Kinds[sentence.kind], "unknown kind: " .. tostring(sentence.kind))
		local rule = { name = sentence.name, kind = sentence.kind, keys = sentence.keys, needs = sentence.needs,
			pattern = lex.Pattern(sentence.pattern), apply = kind(h) }
		built.list[#built.list + 1] = rule
		if rule.keys then
			for _, key in ipairs(rule.keys) do
				built.byKey[key] = built.byKey[key] or {}
				table.insert(built.byKey[key], rule)
			end
		else
			table.insert(built.generic, rule)
		end
	end
	return built
end

-- The rules of `locale`, built on first use; the reference language's when there is no pack for it.
function Rules.For(locale)
	if not Languages.builders[locale] then locale = Languages.DEFAULT end
	local built = Rules.built[locale]
	if not built then
		built = Rules.Build(Languages.builders[locale]())
		Rules.built[locale] = built
	end
	return built, locale
end

-- enUS: the reference language ---------------------------------------------------------------------
-- The fallback for clients without a pack. A new language copies this shape: the same word fields,
-- and sentences that use the same kinds.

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
			intellect = "intellect", intelligence = "intellect", health = "health", defense = "defense",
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

-- The reference language's rules, for tests and tools that read them.
do
	local reference = Rules.For(Languages.DEFAULT)
	Rules.list, Rules.byKey, Rules.generic = reference.list, reference.byKey, reference.generic
end
