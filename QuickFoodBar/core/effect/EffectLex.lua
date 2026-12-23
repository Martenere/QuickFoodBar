-- Words and numbers of food effect texts, for any client language. Pure Lua: no WoW API. Used by
-- EffectRules; knows nothing about display.
--
-- Lex.New(words) makes the lexer of one language from its word table (lang/enUS.lua shows every
-- field). The language packs register in EffectLanguages, here, so they can load in any order
-- after this file.
local _, ns = ...

local Lex = {}
ns.EffectLex = Lex

-- Language packs: locale -> function returning { words, sentences } (see EffectRules). The function
-- runs only when the client uses that language, so other languages cost no tables.
local Languages = { builders = {}, labels = {}, DEFAULT = "enUS" }
ns.EffectLanguages = Languages

function Languages.Register(locale, build)
	Languages.builders[locale] = build
end

-- Display labels of a language: { short = {...}, long = {...}, words = {...} }, with the keys of
-- EffectFormat.LABELS (the reference labels). A missing key shows the reference label.
function Languages.RegisterLabels(locale, labels)
	Languages.labels[locale] = labels
end

-- Stats that are rates per 5 seconds: their unit is "per5" in every language.
local PER5 = { manaRegen = true, healthRegen = true }

-- Text without its client codes, plural words too.
function Lex.Strip(text)
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T[^|]*|t", ""):gsub("|4[^;|]*;", "")
	return (text:gsub("\194\160", " "))
end

-- Client codes to plain text, in any language: "1 |4Sec:Sec;" -> "1 Sec" (singular after 1), colour
-- codes and textures ("|T134062:24|t") removed, no-break spaces to spaces. Three forms are the Slavic
-- ones. Spacing and line breaks are kept.
function Lex.Expand(text)
	if not text:find("|", 1, true) and not text:find("\194\160", 1, true) then return text end
	text = text:gsub("(%d[%d%.,]*)(%s*)|4([^;|]*);", function(number, space, forms)
		local one, few, many = forms:match("^([^:]*):([^:]*):?(.*)$")
		if not one then return number .. space .. forms end
		local digits = number:gsub("%D", "")
		local n = tonumber(digits)
		if many == "" then return number .. space .. (n == 1 and one or few) end
		local tens, last = n % 100, n % 10
		if last == 1 and tens ~= 11 then return number .. space .. one end
		if last >= 2 and last <= 4 and (tens < 12 or tens > 14) then return number .. space .. few end
		return number .. space .. many
	end)
	text = text:gsub("|4[^;|]*:([^:;|]*);", "%1")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T[^|]*|t", "")
	return (text:gsub("\194\160", " "))
end

-- Reason the text looks partly loaded, or nil. The client fills the Use text from parts; a part
-- still loading is empty and leaves a hole: spaces at the start or end, or two spaces inside a
-- sentence.
function Lex.Hole(text)
	if not text:find("%S") then return "empty" end
	if text:find("^%s") then return "leading-space" end
	if text:find("%s$") then return "trailing-space" end
	if text:find("[^%.!%?%s]  ") then return "gap" end
end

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

	L.Expand = Lex.Expand

	local function Clean(text)
		return (text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
	end

	-- Words ending in "." that do not end a sentence (optional, lower case): deDE "sek." in
	-- "18 Sek. insgesamt". A doubled stop ("Min..") still ends one.
	local abbreviations = {}
	for _, word in ipairs(words.abbreviations or {}) do abbreviations[word] = true end
	local hasAbbreviations = next(abbreviations) ~= nil

	-- Sentences of the (expanded) text, in order: { raw = "Restores 72 health over 18 sec.",
	-- clean = "Restores 72 health over 18 sec" }. Splits on line breaks and on ".", "!" or "?" followed
	-- by a space, so "61.2" and "5%." stay whole, and not after an abbreviation. Whitespace inside a
	-- sentence becomes one space.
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
			local pos, from = 1, 1
			while true do
				local stop, after = line:find("[%.!%?]+%s+", from)
				if not stop then break end
				if hasAbbreviations and abbreviations[line:sub(1, after):match("(%S+)%s+$"):lower()] then
					from = after + 1
				else
					Add(line:sub(pos, after))
					pos, from = after + 1, after + 1
				end
			end
			Add(line:sub(pos))
		end
		return out
	end

	-- Rewrite rules (optional): { pattern, replacement } pairs applied in order to each sentence
	-- before it is matched, to bring a language's word order to the sentence patterns ("{NUM}" works
	-- here too). deDE drops "Punkt(e)" and moves "5 Min. lang" to the end.
	local rewrites = {}
	for i, rule in ipairs(words.rewrite or {}) do rewrites[i] = { L.Pattern(rule[1]), rule[2] } end

	function L.Rewrite(sentence)
		for _, rule in ipairs(rewrites) do sentence = sentence:gsub(rule[1], rule[2]) end
		return sentence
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
