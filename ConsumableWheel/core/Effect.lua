-- Food effect text ("Use: ..." line) to a short summary. Pure Lua: no WoW API.
-- Patterns are for the enUS client. Text that does not match gives no summary.
local _, ns = ...

local Effect = {}
ns.Effect = Effect

local STATS = {
	Stamina = "Sta", Spirit = "Spi", Strength = "Str", Agility = "Agi", Intellect = "Int",
}

local function Round(text)
	return tostring(math.floor(tonumber((text:gsub(",", ""))) + 0.5))
end

-- "12 Stamina and Spirit" -> "+12 Sta/Spi", "5 Fishing skill" -> "+5 Fishing"
local function ShortBuff(text)
	text = text:gsub(" and ", "/"):gsub(", ", "/"):gsub(" [Ss]kill", "")
	for long, short in pairs(STATS) do text = text:gsub(long, short) end
	return "+" .. text
end

-- Effect: { health, mana, buff, xp } (strings, any can be nil)
function Effect.Parse(text)
	local effect = {}
	local health = text:match("([%d%.,]+) health")
	local mana = text:match("([%d%.,]+) mana")
	effect.health = health and Round(health)
	effect.mana = mana and Round(mana)
	local buff = text:match("well fed and gain (.-) for %d+") or text:match("[Gg]ain (%d+ %a.-) for %d+")
	effect.buff = buff and ShortBuff(buff)
	local xp = text:match("(%d+)%%[^.]-experience") or text:match("experience[^.]-(%d+)%%")
	effect.xp = xp and ("+" .. xp .. "% XP")
	return effect
end

-- "875 HP · 1345 MP · +12 Sta/Spi". nil when nothing is known.
function Effect.Short(effect)
	local parts = {}
	if effect.health then parts[#parts + 1] = effect.health .. " HP" end
	if effect.mana then parts[#parts + 1] = effect.mana .. " MP" end
	if effect.buff then parts[#parts + 1] = effect.buff end
	if effect.xp then parts[#parts + 1] = effect.xp end
	if #parts == 0 then return nil end
	return table.concat(parts, " · ")
end

-- Text to show under the item: the full effect text, or its summary.
function Effect.Describe(text, full)
	if not text or text == "" then return nil end
	if full then return text end
	return Effect.Short(Effect.Parse(text))
end
