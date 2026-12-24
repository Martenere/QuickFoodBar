-- Which items restore health or mana at once, and the macro lines that use the strongest one the
-- player has. Pure Lua: no WoW API.
--
-- Item: { itemID, effect (from Effect.Read, or nil) } and whatever else the caller keeps on it.
local _, ns = ...

local Potions = {}
ns.Potions = Potions

Potions.KINDS = { "heal", "mana" }
Potions.MACRO_LIMIT = 255 -- characters the client keeps of a macro

local RESOURCE = { heal = "health", mana = "mana" }

-- "heal", "mana" or "both" for an effect that only restores health or mana at once; nil for any other
-- (food and drink restore over time, an unknown or partly loaded text tells nothing).
function Potions.Kind(effect)
	if not effect or effect.partial or effect.seated or #effect.restores == 0 then return nil end
	local health, mana = false, false
	for _, restore in ipairs(effect.restores) do
		if restore.timing ~= "instant" then return nil end
		if restore.resource == "health" then
			health = true
		elseif restore.resource == "mana" then
			mana = true
		else
			return nil
		end
	end
	if health and mana then return "both" end
	return health and "heal" or "mana"
end

-- How much of `resource` the effect restores: the middle of "70 to 90". 0 when the amount is not known.
local function Strength(effect, resource)
	local total = 0
	for _, restore in ipairs(effect.restores) do
		if restore.resource == resource and restore.amount then
			total = total + (restore.amount + (restore.max or restore.amount)) / 2
		end
	end
	return total
end

-- { heal = { item... }, mana = { item... } }: the items of each kind, strongest first. An item that
-- restores both is in both lists.
function Potions.Plan(items)
	local plan = {}
	for _, kind in ipairs(Potions.KINDS) do
		local list, resource = {}, RESOURCE[kind]
		for _, item in ipairs(items) do
			local itemKind = Potions.Kind(item.effect)
			if itemKind == kind or itemKind == "both" then list[#list + 1] = item end
		end
		table.sort(list, function(a, b)
			local strengthA, strengthB = Strength(a.effect, resource), Strength(b.effect, resource)
			if strengthA ~= strengthB then return strengthA > strengthB end
			return a.itemID < b.itemID
		end)
		plan[kind] = list
	end
	return plan
end

-- One "/use item:ID" line per item, in order: the client runs every line, and a line for an item that
-- is gone or on cooldown does nothing. Items that do not fit in `limit` characters are left out.
function Potions.Macro(items, limit)
	local text = ""
	for _, item in ipairs(items) do
		local line = "/use item:" .. item.itemID
		local longer = text == "" and line or text .. "\n" .. line
		if #longer > (limit or Potions.MACRO_LIMIT) then break end
		text = longer
	end
	return text
end
