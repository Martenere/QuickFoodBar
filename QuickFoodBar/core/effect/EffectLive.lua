-- The effect of a known food spell in any client language. Pure Lua: no WoW API.
--
-- EffectData (generated from the English texts, scripts/effect_data.lua) says what each spell does;
-- the player's own text is read for its numbers only, so no words of its language are needed.
-- tests/core/effect/effect_live_spec.lua shows what counts as a fit.
local _, ns = ...

local Lex = ns.EffectLex

local Live = {}
ns.EffectLive = Live

-- spellID -> text -> effect. Texts that may still be loading are left out.
local cache = {}

-- The text without its cooldown, the bracket at the end: "(1 Sec Cooldown)", "(… de recharge.)",
-- "(…).", "（…冷却）。". Items share a spell but not its cooldown.
local function WithoutCooldown(text)
	text = text:gsub("%s*%([^()]*%)[%.%s]*$", "")
	return text:match("^(.*)（.-）[。%s]*$") or text
end

-- The numbers of the text's effect, in order. A separator and exactly three digits are thousands.
function Live.Numbers(text)
	text = WithoutCooldown(Lex.Strip(text))
	text = text:gsub("\226\128\175", " ") -- narrow no-break space
	text = text:gsub("%f[%d](%d%d?%d?)[%., ](%d%d%d)%f[%D]", "%1%2")
	local out = {}
	for whole, decimals in text:gmatch("(%d+)([%.,]?%d*)") do
		decimals = decimals:sub(2)
		out[#out + 1] = tonumber(decimals ~= "" and (whole .. "." .. decimals) or whole)
	end
	return out
end

local function Count(numbers)
	local counts = {}
	for _, n in ipairs(numbers) do counts[n] = (counts[n] or 0) + 1 end
	return counts
end

-- The one number `a` holds more often than `b`: number, how many more. false when there are several,
-- nil when there is none.
local function Surplus(a, b)
	local number, more
	for n, count in pairs(a) do
		local d = count - (b[n] or 0)
		if d > 0 then
			if number then return false end
			number, more = n, d
		end
	end
	return number, more
end

local function Contains(list, value)
	for _, v in ipairs(list) do
		if v == value then return true end
	end
	return false
end

-- How `live` numbers read as the `expected` ones: old amount, new amount (both nil when they are the
-- same numbers). false when they do not, or could in more than one way: the old amount must be gone
-- from the text, be an amount wherever it stood, and the new one must not be a number the text had.
local function Compare(record, expected, live)
	local old, gone = Surplus(expected, live)
	local new, came = Surplus(live, expected)
	if old == nil and new == nil then return nil end
	if not old or not new or gone ~= came or live[old] then return false end
	if not Contains(record.amounts, old) or Contains(record.numbers, new) then return false end
	return old, new
end

local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end

local AMOUNTS = { "amount", "max", "percent" }
local function Replace(effect, old, new)
	local function Apply(part)
		for _, key in ipairs(AMOUNTS) do
			if part[key] == old then part[key] = new end
		end
	end
	for _, restore in ipairs(effect.restores) do Apply(restore) end
	for _, buff in ipairs(effect.buffs) do Apply(buff) end
	if effect.xp then Apply(effect.xp) end
end

local function FromRecord(record)
	return { restores = Copy(record.restores or {}), buffs = Copy(record.buffs or {}), procs = Copy(record.procs or {}),
		other = {}, xp = Copy(record.xp), seated = record.seated, drunk = record.drunk, alcohol = record.alcohol,
		usableIn = record.usableIn, feast = Copy(record.feast) }
end

local function Build(record, text)
	local effect = FromRecord(record)
	effect.text = Lex.Expand(text)
	local numbers = Live.Numbers(text)
	local live, expected = Count(numbers), Count(record.numbers)
	local fewer = #record.numbers - #numbers
	local old, new = false, nil
	if fewer == 0 then
		old, new = Compare(record, expected, live)
		-- The experience sentence can be missing: then the "new" number is a stray one, like a cooldown.
		if record.xp and old == record.xp.percent then old, new = false, nil end
	elseif fewer == 1 and record.xp then
		local percent = record.xp.percent
		expected[percent] = expected[percent] > 1 and expected[percent] - 1 or nil
		old, new = Compare(record, expected, live)
		if old ~= false then effect.xp = nil end
	end
	if old then
		Replace(effect, old, new)
		effect.changed = true
	end
	effect.partial = Lex.Hole(text) or (old == false and fewer > 0 and "missing-number") or nil
	effect.stale = (old == false or effect.partial ~= nil) or nil
	return effect
end

-- The effect of `text` (an item's Use text) for its spell, or nil for a spell not in the table. Shared
-- and cached: do not change it. `changed`: an amount is the text's, not the table's. `stale`: show the
-- text itself. `partial`: the text looks partly loaded (a reason); always stale too.
function Live.Read(text, spellID)
	local record = spellID and ns.EffectData[spellID]
	if not record then return nil end
	local texts = cache[spellID]
	local effect = texts and texts[text]
	if effect then return effect end
	effect = Build(record, text)
	if not effect.partial then
		if not texts then texts = {}; cache[spellID] = texts end
		texts[text] = effect
	end
	return effect
end

-- What the table says the spell does, without an item's text; nil for an unknown spell.
function Live.Known(spellID)
	local record = ns.EffectData[spellID]
	return record and FromRecord(record)
end
