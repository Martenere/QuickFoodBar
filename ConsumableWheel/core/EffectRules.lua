-- Sentence rules of food effect texts (enUS). Pure Lua: no WoW API; knows nothing about display.
--
-- A rule: { name, keys, pattern, needs, apply }.
--   keys:    first words (lower case) a matching sentence starts with, or "(" for "(5 Min Cooldown)".
--            No keys: the rule is tried on every sentence, after the keyed ones.
--   pattern: anchored Lua pattern, matched against the sentence without its end punctuation.
--   needs:   "restore" or "buff": the sentence only comes next to that part ("Must remain seated",
--            "Additionally, …"). The parser flags a text without it as partly loaded.
--   apply(effect, ...captures): fill in the effect and return true; return false when the captures
--            make no sense (the next rule is tried; leave the effect untouched then); or return a
--            string: the sentence is handled and that rest is matched again.
-- To add a rule, add one Rule{} below.
local _, ns = ...

local Lex = ns.EffectLex
local NUM = Lex.NUM

local Rules = { list = {}, byKey = {}, generic = {} }
ns.EffectRules = Rules

local function Rule(rule)
	local list = Rules.list
	list[#list + 1] = rule
	if rule.keys then
		for _, key in ipairs(rule.keys) do
			Rules.byKey[key] = Rules.byKey[key] or {}
			table.insert(Rules.byKey[key], rule)
		end
	else
		table.insert(Rules.generic, rule)
	end
end

local function Append(list, items)
	for _, item in ipairs(items) do list[#list + 1] = item end
end

-- "2,451 health and 4,240 mana" -> restores, or nil when a word is not a resource.
-- An item without a number shares the one before it ("1313 to 2188 health and mana").
local function Restores(list, timing, seconds)
	local out = {}
	for _, item in ipairs(Lex.Items(list)) do
		local amount, words = Lex.Amount(item)
		local resource = Lex.Resource((words:gsub("^of your ", "")))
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
-- -> buffs with `fields` copied in, or nil when a word is not a stat. An item without a number joins
-- the group (and amount) of the item before it.
local function Buffs(effect, list, fields)
	local out = {}
	local group = effect.groups or 0
	for _, item in ipairs(Lex.Items(list)) do
		local amount, words = Lex.Amount(item)
		local zone
		local stat_words, zone_words = words:match("^(.-) while in (.+)$")
		if stat_words then words, zone = stat_words, zone_words end
		local stat, unit, skill = Lex.Stat(words)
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

local SIGNS = { increases = 1, improves = 1, decreases = -1, reduces = -1 }

-- "Increases your Intellect by 4 and decreases your Stamina by 5" -> buffs, or nil.
-- "Increases damage done from spells by up to 23", "Improves your chance to hit by 2%",
-- "Increases your health by 23 to 37, but decreases your spirit by 4".
local function Changes(effect, head, fields)
	local out = {}
	local group = effect.groups or 0
	for _, clause in ipairs(Lex.Items((head:gsub(", but ", ", ")))) do
		local verb, words, by = clause:match("^(%a+) (.+) by (.+)$")
		local sign = verb and SIGNS[verb:lower()]
		if not sign then return nil end
		local amount, rest = Lex.Amount(by)
		if amount.amount == nil or rest ~= "" then return nil end
		local stat, unit, skill = Lex.Stat(words)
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

local function Duration(n, unit)
	return Lex.Seconds(n, unit)
end

-- Restores ------------------------------------------------------------------------------------

Rule{
	name = "restorePerSecond", keys = { "restores" },
	pattern = "^Restores (.+) per second for (" .. NUM .. ") (%a+)$",
	apply = function(effect, list, n, unit)
		local restores = Restores(list, "per_second", Duration(n, unit))
		if not restores then return false end
		Append(effect.restores, restores)
		return true
	end,
}

local function RestoreOver(effect, list, n, unit)
	local restores = Restores(list, "over", Duration(n, unit))
	if not restores then return false end
	Append(effect.restores, restores)
	return true
end

Rule{ name = "restoreOver", keys = { "restores" }, pattern = "^Restores (.+) over (" .. NUM .. ") (%a+)$", apply = RestoreOver }

local function RestoreInstant(effect, list)
	local restores = Restores(list, "instant")
	if not restores then return false end
	Append(effect.restores, restores)
	return true
end

Rule{ name = "restoreInstant", keys = { "restores" }, pattern = "^Restores (.+)$", apply = RestoreInstant }
Rule{ name = "instantRestore", keys = { "instantly" }, pattern = "^Instantly restores (.+)$", apply = RestoreInstant }

Rule{
	name = "instantHeal", keys = { "instantly" },
	pattern = "^Instantly heals (" .. NUM .. ") damage$",
	apply = function(effect, n)
		Append(effect.restores, { { resource = "health", amount = Lex.Number(n), timing = "instant" } })
		return true
	end,
}

-- "Heals 283 damage over 21 sec, assuming you don't bite down on a poison sac."
Rule{
	name = "healsOver", keys = { "heals" },
	pattern = "^Heals (" .. NUM .. ") damage over (" .. NUM .. ") (%a+)(.*)$",
	apply = function(effect, n, d, unit, tail)
		local seconds = Duration(d, unit)
		if not seconds then return false end
		Append(effect.restores, { { resource = "health", amount = Lex.Number(n), timing = "over", seconds = seconds } })
		tail = tail:gsub("^,? *", "")
		if tail ~= "" then table.insert(effect.other, tail) end
		return true
	end,
}

-- Era: "Also restores 8 Mana every 5 seconds for 10 min." is a buff, not a restore.
Rule{
	name = "alsoRegen", keys = { "also" }, needs = "restore",
	pattern = "^Also restores (" .. NUM .. " %a+ every 5 seconds) for (" .. NUM .. ") (%a+)$",
	apply = function(effect, list, n, unit)
		local buffs = Buffs(effect, list, { trigger = "use", seconds = Duration(n, unit) })
		if not buffs then return false end
		Append(effect.buffs, buffs)
		return true
	end,
}

Rule{ name = "alsoRestore", keys = { "also" }, needs = "restore", pattern = "^Also restores (.+) over (" .. NUM .. ") (%a+)$", apply = RestoreOver }

Rule{
	name = "seated", keys = { "must" }, needs = "restore",
	pattern = "^Must remain seated while (%a+)$",
	apply = function(effect, activity)
		effect.seated = activity:lower()
		return true
	end,
}

-- Buffs ---------------------------------------------------------------------------------------

-- "If you spend at least 10 sec eating, you will become well fed and gain 1 Agility for 15 min."
-- Also: "10 seconds", no comma, "Well Fed", "refreshed", and the bare "you will become … " clause.
Rule{
	name = "wellFed", needs = "restore",
	pattern = "^(.-)[Yy]ou will become .- and gain (.+) for (" .. NUM .. ") (%a+)$",
	apply = function(effect, prefix, list, n, unit)
		if prefix ~= "" and not prefix:match("^If you spend at least " .. NUM .. " %a+ %a+,? $") then return false end
		local seconds = Duration(n, unit)
		local buffs = seconds and Buffs(effect, list, { trigger = "well_fed", seconds = seconds })
		if not buffs then return false end
		Append(effect.buffs, buffs)
		return true
	end,
}

local function Change(fields)
	return function(effect, head, n, unit)
		local seconds = n and Duration(n, unit)
		if n and not seconds then return false end
		local f = { trigger = "use", seconds = seconds, permanent = not n or nil }
		for k, v in pairs(fields or {}) do f[k] = v end
		local buffs = Changes(effect, head, f)
		if not buffs then return false end
		Append(effect.buffs, buffs)
		return true
	end
end

Rule{
	name = "xpIncrease", keys = { "increases" },
	pattern = "^Increases experience gained from (.-) by (" .. NUM .. ")%% for (" .. NUM .. ") (%a+)$",
	apply = function(effect, source, percent, n, unit)
		effect.xp = { percent = Lex.Number(percent), source = source, seconds = Duration(n, unit) }
		return true
	end,
}

-- "Increases Stamina by 10 for 15 min", "Increases Spirit by 25, but decreases Intelligence by 5 for
-- 15 min", "Improves your chance to hit with attacks by 2% for 1 hour".
Rule{ name = "statChange", keys = { "increases", "improves" }, pattern = "^(.+) for (" .. NUM .. ") (%a+)$", apply = Change() }
-- "Increases Stamina by 25 when consumed."
Rule{ name = "statPermanent", keys = { "increases", "improves" }, pattern = "^(.+) when consumed$", apply = Change() }
-- "Also increases your Strength by 10 for 10 min."
Rule{ name = "alsoIncreases", keys = { "also" }, needs = "restore", pattern = "^Also (.+) for (" .. NUM .. ") (%a+)$", apply = Change() }

Rule{
	name = "xpKills", keys = { "additionally" }, needs = "buff",
	pattern = "^Additionally, experience gained from kills is increased by (" .. NUM .. ")%%$",
	apply = function(effect, percent)
		effect.xp = { percent = Lex.Number(percent), source = "kills" }
		return true
	end,
}

-- Other parts ---------------------------------------------------------------------------------

-- "Increases Stamina by 10 for 15 min and gets you drunk to boot" -> drunk, then the rest again.
Rule{
	name = "drunk",
	pattern = "^(.+) and gets you drunk to boot$",
	apply = function(effect, rest)
		effect.drunk = true
		return rest
	end,
}

Rule{
	name = "alcohol", keys = { "a", "an" },
	pattern = "^An? (.-) ?alcoholic beverage$",
	apply = function(effect, strength)
		effect.alcohol = strength
		return true
	end,
}

Rule{
	name = "proc", keys = { "occasionally" },
	pattern = "^Occasionally (.+) for the next (" .. NUM .. ") (%a+)$",
	apply = function(effect, action, n, unit)
		local seconds = Duration(n, unit)
		if not seconds then return false end
		table.insert(effect.procs, { action = action, seconds = seconds })
		return true
	end,
}

Rule{
	name = "cooldown", keys = { "(" },
	pattern = "^%((" .. NUM .. ") (%a+) [Cc]ooldown%)$",
	apply = function(effect, n, unit)
		effect.cooldown = Duration(n, unit)
		return effect.cooldown ~= nil
	end,
}

Rule{
	name = "usableIn", keys = { "usable" },
	pattern = "^Usable only inside (.+)$",
	apply = function(effect, zone)
		effect.usableIn = zone
		return true
	end,
}

Rule{
	name = "feast", keys = { "serve" }, needs = "restore",
	pattern = "^Serve a delicious feast that lasts for (" .. NUM .. ") (%a+) and serves up to (" .. NUM .. ") players$",
	apply = function(effect, n, unit, players)
		effect.feast = { seconds = Duration(n, unit), players = Lex.Number(players) }
		return true
	end,
}

-- The "Food" title line of a feast; the restore line follows it.
Rule{ name = "foodTitle", keys = { "food" }, needs = "restore", pattern = "^Food$", apply = function() return true end }
