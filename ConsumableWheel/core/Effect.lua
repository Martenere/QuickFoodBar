-- Food effect text ("Use: ..." line) to a short summary. Pure Lua: no WoW API.
-- Patterns are for the enUS client. Text that does not match gives no summary.
local _, ns = ...

local Effect = {}
ns.Effect = Effect

local STATS = {
	Stamina = "Sta", Spirit = "Spi", Strength = "Str", Agility = "Agi", Intellect = "Int",
}

local function Number(text)
	return tonumber((text:gsub(",", "")))
end

local function Round(value)
	return tostring(math.floor(value + 0.5))
end

-- "875 HP (32/s)"; without a duration, "875 HP".
local function Amount(total, seconds, unit)
	local text = Round(total) .. " " .. unit
	if seconds and seconds > 0 then text = text .. " (" .. Round(total / seconds) .. "/s)" end
	return text
end

-- "12 Stamina and Spirit" -> "+12 Sta/Spi", "5 Fishing skill" -> "+5 Fishing"
local function ShortBuff(text)
	text = text:gsub(" and ", "/"):gsub(", ", "/"):gsub(" [Ss]kill", "")
	for long, short in pairs(STATS) do text = text:gsub(long, short) end
	return "+" .. text
end

-- Effect: { health, mana, seconds, buff, xp }. health, mana and seconds are numbers; buff and xp
-- are short strings. Any can be nil.
function Effect.Parse(text)
	local effect = {}
	local health = text:match("([%d%.,]+) health")
	local mana = text:match("([%d%.,]+) mana")
	local seconds = text:match("over ([%d%.]+) sec")
	effect.health = health and Number(health)
	effect.mana = mana and Number(mana)
	effect.seconds = seconds and tonumber(seconds)
	local buff = text:match("well fed and gain (.-) for %d+") or text:match("[Gg]ain (%d+ %a.-) for %d+")
	effect.buff = buff and ShortBuff(buff)
	local xp = text:match("(%d+)%%[^.]-experience") or text:match("experience[^.]-(%d+)%%")
	effect.xp = xp and ("+" .. xp .. "% XP")
	return effect
end

-- "875 HP (32/s) · +12 Sta/Spi". nil when nothing is known.
function Effect.Short(effect)
	local parts = {}
	if effect.health then parts[#parts + 1] = Amount(effect.health, effect.seconds, "HP") end
	if effect.mana then parts[#parts + 1] = Amount(effect.mana, effect.seconds, "MP") end
	if effect.buff then parts[#parts + 1] = effect.buff end
	if effect.xp then parts[#parts + 1] = effect.xp end
	if #parts == 0 then return nil end
	return table.concat(parts, " · ")
end

-- The effect gives more than health or mana: a stat buff or an experience bonus.
function Effect.HasBonus(text)
	if not text or text == "" then return false end
	local effect = Effect.Parse(text)
	return effect.buff ~= nil or effect.xp ~= nil
end

-- The resource whose fullness decides if using the item is wasted: "health", "mana" or "both".
-- nil for items with a bonus (the buff always counts) or with no health or mana effect.
function Effect.Resource(text)
	if not text or text == "" or Effect.HasBonus(text) then return nil end
	local effect = Effect.Parse(text)
	if effect.health and effect.mana then return "both" end
	if effect.health then return "health" end
	if effect.mana then return "mana" end
end

-- Text to show under the item: the full effect text, or its summary.
-- Text the parser does not know (other languages, unusual wording) is shown in full.
function Effect.Describe(text, full)
	if not text or text == "" then return nil end
	if full then return text end
	return Effect.Short(Effect.Parse(text)) or text
end
