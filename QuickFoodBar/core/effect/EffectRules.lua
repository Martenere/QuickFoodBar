-- Sentence rules of food effect texts. Pure Lua: no WoW API; knows nothing about display.
--
-- Two halves:
--   Kinds (shared by every language): what a sentence means. A kind turns the captures of a sentence
--   into the neutral effect table (restores, buffs, xp, ...).
--   Language packs (one per client language, in lang/): the words (see EffectLex) and the
--   sentences, each a pattern that names its kind. They register in EffectLanguages before this file
--   loads; lang/enUS.lua is the reference language and shows every field.
--
-- A sentence: { name, kind, keys, pattern, needs }.
--   kind:    the key of a kind below; its captures must come in the order the kind takes them.
--   keys:    first words (lower case) a matching sentence starts with, or "(" for "(5 Min Cooldown)".
--            No keys: the rule is tried on every sentence, after the keyed ones.
--   pattern: anchored Lua pattern, matched against the sentence without its end punctuation.
--            "{NUM}" stands for a number in the language's format (no capture: write "({NUM})").
--   needs:   "restore" or "buff": the sentence only comes next to that part ("Must remain seated",
--            "Additionally, …"). The parser flags a text without it as partly loaded.
--   order:   optional: which capture the kind gets first, second, ... ({ 3, 1, 2 }), for languages
--            that put the parts in another order ("im Verlauf von 18 Sek. 72 Gesundheit").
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
-- 1 Agility for 15 min". The prefix must be empty or match the language's `wellFedPrefix` (a pattern,
-- or a list of them).
function Kinds.wellFed(h)
	local prefixes = h.lex.words.wellFedPrefix
	if type(prefixes) == "string" then prefixes = { prefixes } end
	local patterns = {}
	for i, prefix in ipairs(prefixes) do patterns[i] = h.lex.Pattern(prefix) end
	local function Known(prefix)
		for _, pattern in ipairs(patterns) do
			if prefix:match(pattern) then return true end
		end
		return false
	end
	return function(effect, prefix, list, n, unit)
		if prefix ~= "" and not Known(prefix) then return false end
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
		local apply = kind(h)
		local order = sentence.order
		if order then
			local inner = apply
			apply = function(effect, ...)
				local captures, ordered = { ... }, {}
				for i, from in ipairs(order) do ordered[i] = captures[from] end
				return inner(effect, unpack(ordered, 1, #order))
			end
		end
		local rule = { name = sentence.name, kind = sentence.kind, keys = sentence.keys, needs = sentence.needs,
			pattern = lex.Pattern(sentence.pattern), apply = apply }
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

-- The reference language's rules (list, byKey, generic), for tests and tools that read them. Built
-- when first read, so a client in another language builds only its own rules.
local REFERENCE = { list = true, byKey = true, generic = true }
setmetatable(Rules, {
	__index = function(_, key)
		if REFERENCE[key] then return (Rules.For(Languages.DEFAULT))[key] end
	end,
})
