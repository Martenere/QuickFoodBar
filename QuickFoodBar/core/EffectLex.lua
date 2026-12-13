-- Words and numbers of food effect texts (enUS): client codes, sentences, numbers, durations, stat
-- and resource names. Pure Lua: no WoW API. Used by EffectRules; knows nothing about display.
local _, ns = ...

local Lex = {}
ns.EffectLex = Lex

-- A number as written: "72", "1,125", "874.8", "378.0". Use inside a capture.
Lex.NUM = "%d[%d,]*%.?%d*"

local SECONDS = {
	sec = 1, secs = 1, second = 1, seconds = 1, s = 1,
	min = 60, mins = 60, minute = 60, minutes = 60,
	hour = 3600, hours = 3600, hr = 3600, hrs = 3600,
}

local RESOURCES = { health = "health", mana = "mana", energy = "energy", rage = "rage" }

-- Stat words (lower case, without "your ") -> canonical key and, for rates, the unit.
local STATS = {
	stamina = "stamina", spirit = "spirit", strength = "strength", agility = "agility",
	intellect = "intellect", intelligence = "intellect", health = "health", defense = "defense",
	["attack power"] = "attackPower",
	["spell damage"] = "spellDamage", ["damage done from spells"] = "spellDamage",
	["healing power"] = "healingPower", ["healing done by magical spells"] = "healingPower",
	["critical strike chance"] = "critChance",
	["chance to hit"] = "hitChance", ["chance to hit with attacks"] = "hitChance",
	["movement speed"] = "movementSpeed",
	["mana every 5 seconds"] = "manaRegen", ["health every 5 seconds"] = "healthRegen",
}
local PER5 = { manaRegen = true, healthRegen = true }

-- "1,125" -> 1125, "874.8" -> 874.8.
function Lex.Number(text)
	return tonumber((text:gsub(",", "")))
end

-- (n, "min") -> seconds, or nil for an unknown unit.
function Lex.Seconds(n, unit)
	local factor = SECONDS[unit:lower()]
	local value = type(n) == "string" and Lex.Number(n) or n
	return factor and value and value * factor
end

-- "Mana" -> "mana". nil for other words.
function Lex.Resource(word)
	return RESOURCES[word:lower()]
end

-- Stat words -> key, unit, skill. "Healing Power" -> "healingPower"; "your Intellect" -> "intellect";
-- "Fishing Skill" -> "skill", nil, "Fishing"; "Mana every 5 seconds" -> "manaRegen", "per5".
-- nil for unknown words.
function Lex.Stat(words)
	local lower = words:lower():gsub("^your ", "")
	local key = STATS[lower]
	if key then return key, PER5[key] and "per5" or nil end
	local skill = words:gsub("^[Yy]our ", ""):match("^(.-) [Ss]kill$")
	if skill and not skill:find("%d") then return "skill", nil, skill end
end

local function Choose(n, singular, plural)
	return (Lex.Number(n) == 1 and singular or plural)
end

-- Client codes to plain text: "1 |4Sec:Sec;" -> "1 Sec" (singular after 1), colour codes removed,
-- no-break spaces to spaces. Spacing and line breaks are kept.
function Lex.Expand(text)
	if not text:find("|", 1, true) and not text:find("\194\160", 1, true) then return text end
	text = text:gsub("(%d[%d,]*%.?%d*)(%s*)|4([^:;|]*):([^;|]*);", function(n, space, singular, plural)
		return n .. space .. Choose(n, singular, plural)
	end)
	text = text:gsub("|4[^:;|]*:([^;|]*);", "%1")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return (text:gsub("\194\160", " "))
end

local function Clean(text)
	return (text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Sentences of the (expanded) text, in order: { raw = "Restores 72 health over 18 sec.",
-- clean = "Restores 72 health over 18 sec" }. Splits on line breaks and on ".", "!" or "?" followed by
-- a space, so "61.2" and "5%." stay whole. Whitespace inside a sentence becomes one space.
function Lex.Sentences(text)
	local out = {}
	local function Add(piece)
		local raw = Clean(piece)
		if raw ~= "" then
			local clean = raw:gsub("[%.!%?]+$", "")
			out[#out + 1] = { raw = raw, clean = clean }
		end
	end
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local pos = 1
		while true do
			local stop, after = line:find("[%.!%?]+%s+", pos)
			if not stop then break end
			Add(line:sub(pos, after))
			pos = after + 1
		end
		Add(line:sub(pos))
	end
	return out
end

-- Split a list on ", and ", ", " and " and ": "25 Spell Damage, 55 Healing Power, and 10 Stamina".
-- A comma counts only with a space after it, so "1,125" stays whole.
function Lex.Items(text)
	local out = {}
	text = text:gsub(", and ", ", "):gsub(" and ", ", ")
	local pos = 1
	while true do
		local from, to = text:find(", ", pos, true)
		out[#out + 1] = text:sub(pos, (from or 0) - 1)
		if not from then break end
		pos = to + 1
	end
	return out
end

local NUM = Lex.NUM
local RANGE = "^(" .. NUM .. ") to (" .. NUM .. ") (.+)$"
local RANGE_ONLY = "^(" .. NUM .. ") to (" .. NUM .. ")$"
local UP_TO = "^up to (" .. NUM .. ")%%? ?(.*)$"
local PERCENT = "^(" .. NUM .. ")%% (.+)$"
local PERCENT_ONLY = "^(" .. NUM .. ")%%$"
local PLAIN = "^(" .. NUM .. ") (.+)$"
local PLAIN_ONLY = "^(" .. NUM .. ")$"

-- An amount and the words after it: "875 to 1,125 health" -> { amount = 875, max = 1125 }, "health".
-- "2% of your health" -> { percent = true, amount = 2 }, "of your health". No number -> {}, words.
-- Words may be "" ("by 5" -> "5").
function Lex.Amount(text)
	local low, high, rest = text:match(RANGE)
	if low then return { amount = Lex.Number(low), max = Lex.Number(high) }, rest end
	low, high = text:match(RANGE_ONLY)
	if low then return { amount = Lex.Number(low), max = Lex.Number(high) }, "" end
	local n = text:match(PERCENT_ONLY)
	if n then return { amount = Lex.Number(n), percent = true }, "" end
	n, rest = text:match(PERCENT)
	if n then return { amount = Lex.Number(n), percent = true }, rest end
	n = text:match(PLAIN_ONLY)
	if n then return { amount = Lex.Number(n) }, "" end
	n, rest = text:match(PLAIN)
	if n then return { amount = Lex.Number(n) }, rest end
	n, rest = text:match(UP_TO)
	if n then return { amount = Lex.Number(n), percent = text:find("%%") ~= nil or nil }, rest end
	return {}, text
end
