-- Words and numbers of food effect texts, for any client language. Pure Lua: no WoW API. Used by
-- EffectRules; knows nothing about display.
--
-- Lex.New(words) makes the lexer of one language from its word table (see the enUS pack at the end
-- of EffectRules.lua for every field). The language packs register in EffectLanguages, here, so they
-- can load in any order after this file.
local _, ns = ...

local Lex = {}
ns.EffectLex = Lex

-- Language packs: locale -> function returning { words, sentences } (see EffectRules). The function
-- runs only when the client uses that language, so other languages cost no tables.
local Languages = { builders = {}, DEFAULT = "enUS" }
ns.EffectLanguages = Languages

function Languages.Register(locale, build)
	Languages.builders[locale] = build
end

-- Stats that are rates per 5 seconds: their unit is "per5" in every language.
local PER5 = { manaRegen = true, healthRegen = true }

local function Escape(text)
	return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

-- The lexer of one language. Its functions take plain arguments (no self), so rules can hold them.
function Lex.New(words)
	local L = { words = words }

	-- A number as written: "72", "1,125", "874.8", "378.0" (enUS). Use inside a capture.
	local NUM = "%d[%d" .. Escape(words.thousands) .. "]*" .. Escape(words.decimal) .. "?%d*"
	L.NUM = NUM

	-- `pattern` with each "{NUM}" replaced by NUM (no capture).
	function L.Pattern(pattern)
		return (pattern:gsub("{NUM}", function() return NUM end))
	end

	-- "1,125" -> 1125, "874.8" -> 874.8 (enUS).
	function L.Number(text)
		text = text:gsub(Escape(words.thousands), "")
		if words.decimal ~= "." then text = text:gsub(Escape(words.decimal), ".") end
		return tonumber(text)
	end

	-- (n, "min") -> seconds, or nil for an unknown unit.
	function L.Seconds(n, unit)
		local factor = words.seconds[unit:lower()]
		local value = type(n) == "string" and L.Number(n) or n
		return factor and value and value * factor
	end

	-- "Mana" -> "mana". nil for other words.
	function L.Resource(word)
		return words.resources[word:lower()]
	end

	-- Stat words -> key, unit, skill. "Healing Power" -> "healingPower"; "your Intellect" -> "intellect";
	-- "Fishing Skill" -> "skill", nil, "Fishing"; "Mana every 5 seconds" -> "manaRegen", "per5".
	-- nil for unknown words.
	function L.Stat(text)
		local lower = text:lower():gsub(words.statPrefix, "")
		local key = words.stats[lower]
		if key then return key, PER5[key] and "per5" or nil end
		local skill = text:gsub(words.statPrefix, ""):match(words.skill)
		if skill and not skill:find("%d") then return "skill", nil, skill end
	end

	local function Choose(n, singular, plural)
		return (L.Number(n) == 1 and singular or plural)
	end

	-- Client codes to plain text: "1 |4Sec:Sec;" -> "1 Sec" (singular after 1), colour codes removed,
	-- no-break spaces to spaces. Spacing and line breaks are kept.
	local PLURAL = "(" .. NUM .. ")(%s*)|4([^:;|]*):([^;|]*);"
	function L.Expand(text)
		if not text:find("|", 1, true) and not text:find("\194\160", 1, true) then return text end
		text = text:gsub(PLURAL, function(n, space, singular, plural)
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
	-- clean = "Restores 72 health over 18 sec" }. Splits on line breaks and on ".", "!" or "?" followed
	-- by a space, so "61.2" and "5%." stay whole. Whitespace inside a sentence becomes one space.
	function L.Sentences(text)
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

	-- Split a list on its joiners (enUS ", and ", " and ") and ", ":
	-- "25 Spell Damage, 55 Healing Power, and 10 Stamina". A comma counts only with a space after it,
	-- so "1,125" stays whole.
	function L.Items(text)
		local out = {}
		for _, joiner in ipairs(words.listJoiners) do text = text:gsub(Escape(joiner), ", ") end
		local pos = 1
		while true do
			local from, to = text:find(", ", pos, true)
			out[#out + 1] = text:sub(pos, (from or 0) - 1)
			if not from then break end
			pos = to + 1
		end
		return out
	end

	local RANGE = "^(" .. NUM .. ")" .. Escape(words.range) .. "(" .. NUM .. ") (.+)$"
	local RANGE_ONLY = "^(" .. NUM .. ")" .. Escape(words.range) .. "(" .. NUM .. ")$"
	local UP_TO = "^" .. Escape(words.upTo) .. "(" .. NUM .. ")%%? ?(.*)$"
	local PERCENT = "^(" .. NUM .. ")%% (.+)$"
	local PERCENT_ONLY = "^(" .. NUM .. ")%%$"
	local PLAIN = "^(" .. NUM .. ") (.+)$"
	local PLAIN_ONLY = "^(" .. NUM .. ")$"

	-- An amount and the words after it: "875 to 1,125 health" -> { amount = 875, max = 1125 }, "health".
	-- "2% of your health" -> { percent = true, amount = 2 }, "of your health". No number -> {}, words.
	-- Words may be "" ("by 5" -> "5").
	function L.Amount(text)
		local low, high, rest = text:match(RANGE)
		if low then return { amount = L.Number(low), max = L.Number(high) }, rest end
		low, high = text:match(RANGE_ONLY)
		if low then return { amount = L.Number(low), max = L.Number(high) }, "" end
		local n = text:match(PERCENT_ONLY)
		if n then return { amount = L.Number(n), percent = true }, "" end
		n, rest = text:match(PERCENT)
		if n then return { amount = L.Number(n), percent = true }, rest end
		n = text:match(PLAIN_ONLY)
		if n then return { amount = L.Number(n) }, "" end
		n, rest = text:match(PLAIN)
		if n then return { amount = L.Number(n) }, rest end
		n, rest = text:match(UP_TO)
		if n then return { amount = L.Number(n), percent = text:find("%%") ~= nil or nil }, rest end
		return {}, text
	end

	return L
end
