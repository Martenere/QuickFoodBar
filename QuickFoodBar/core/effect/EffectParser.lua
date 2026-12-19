-- Food effect text ("Use:" line without the prefix) -> neutral effect table. Pure Lua: no WoW API;
-- knows nothing about display.
--
-- Steps: expand client codes -> split into sentences -> match each sentence with EffectRules (first
-- match wins; no match -> `other`) -> flag texts that look partly loaded. Results are cached by text.
--
-- The words and sentences come from the language pack of the client's language (Parser.SetLocale;
-- the reference language enUS until then, and for a language without a pack). Only that pack is built.
--
-- The effect table has text, restores, buffs, xp, procs, seated, cooldown, usableIn, feast, drunk,
-- alcohol, other and partial. tests/pinned/effect_client_texts_spec.lua shows the full structure for
-- the client's real texts.
local _, ns = ...

local Rules, Languages = ns.EffectRules, ns.EffectLanguages

local Parser = {}
ns.EffectParser = Parser

Parser.CACHE_LIMIT = 2000
local cache, cached = {}, 0

-- The language in use: { list, byKey, generic, lex } from Rules.For, made on the first parse.
local language
local locale = Languages.DEFAULT

-- Parse texts of `newLocale` ("deDE", from the client's GetLocale) from now on.
function Parser.SetLocale(newLocale)
	if newLocale == locale then return end
	locale, language = newLocale, nil
	cache, cached = {}, 0
end

-- The locale whose pack parses: the one set, or the reference language when it has no pack.
function Parser.Locale()
	return Languages.builders[locale] and locale or Languages.DEFAULT
end

local MAX_PASSES = 4 -- a rule may hand back a rest to match again ("… and gets you drunk to boot")

-- The first word in lower case ("restores"), or the first character. Bytes above 127 count as
-- letters, so words with accents (UTF-8) stay whole.
local function Key(sentence)
	local word = sentence:match("^[%a\128-\255]+")
	return word and word:lower() or sentence:sub(1, 1)
end

local function Apply(rule, effect, first, ...)
	if first == nil then return nil end
	return rule.apply(effect, first, ...)
end

local function Try(effect, rules, sentence, needs)
	if not rules then return nil end
	for _, rule in ipairs(rules) do
		local result = Apply(rule, effect, sentence:match(rule.pattern))
		if result then
			if rule.needs then needs[rule.needs] = true end
			return result
		end
	end
end

local function Match(effect, sentence, needs)
	for _ = 1, MAX_PASSES do
		local result = Try(effect, language.byKey[Key(sentence)], sentence, needs) or Try(effect, language.generic, sentence, needs)
		if type(result) ~= "string" then return result end
		sentence = result
	end
end

-- Reason the text looks partly loaded, or nil. The client fills the Use text from parts; a part
-- still loading is empty and leaves a hole: spaces at the start or end, two spaces inside a
-- sentence, or an add-on sentence without the part it adds to.
local function Partial(text, effect, needs)
	if not text:find("%S") then return "empty" end
	if text:find("^%s") then return "leading-space" end
	if text:find("%s$") then return "trailing-space" end
	if text:find("[^%.!%?%s]  ") then return "gap" end
	if needs.restore and #effect.restores == 0 then return "missing-restore" end
	if needs.buff and #effect.buffs == 0 then return "missing-buff" end
end

local function Build(text)
	language = language or Rules.For(locale)
	local lex = language.lex
	local expanded = lex.Expand(text)
	local effect = { text = expanded, restores = {}, buffs = {}, procs = {}, other = {} }
	local needs = {}
	for _, sentence in ipairs(lex.Sentences(expanded)) do
		if not Match(effect, lex.Rewrite(sentence.clean), needs) then
			effect.other[#effect.other + 1] = sentence.raw
		end
	end
	effect.groups = nil
	effect.partial = Partial(expanded, effect, needs)
	return effect
end

-- The effect of a Use text. Shared and cached: do not change the returned table.
-- effect.partial is set (a reason string) when the text looks partly loaded; such results are not
-- cached, so a later call with the loaded text parses again.
function Parser.Parse(text)
	local effect = cache[text]
	if effect then return effect end
	effect = Build(text)
	if not effect.partial then
		if cached >= Parser.CACHE_LIMIT then cache, cached = {}, 0 end
		cache[text], cached = effect, cached + 1
	end
	return effect
end

-- For tests and benchmarks.
function Parser.ClearCache()
	cache, cached = {}, 0
end
