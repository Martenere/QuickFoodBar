-- Fake WoW bag, item and player API for specs.
--
-- FakeWoW.Install({
--   level = 60, combat = false, health = { 100, 100 }, mana = { 50, 100 },  -- { current, max }
--   secretMana = false,
--   items = { [itemID] = { name, icon, quality, classID, subClassID, itemLevel, minLevel, effect, uncached,
--     unusable } },
--   bags  = { [bagID] = { size = 16, [slot] = { itemID, count } } },
--   equipped = { [inventorySlot] = itemID },  -- 16 main hand, 17 off hand
-- })
-- unusable = true: the character cannot use the item (C_PlayerInfo.CanUseItem). Like the client,
-- CanUseItem is also false for an item whose data is not loaded (uncached).
-- An item with uncached = true has no GetItemInfo data yet. effect: its "Use:" text;
-- effectLoading = true hides it from the tooltip (data not loaded yet).
--
-- Like the Forever client, current health is a secret value: comparing or reading it raises an error.
-- Mana is readable unless secretMana = true. Colour curves (C_CurveUtil) and UnitHealthPercent /
-- UnitPowerPercent evaluate secret values the way the client does.
local FakeWoW = {}

-- A secret value: any comparison or arithmetic raises the client's error.
local function SecretError()
	error("attempt to compare a secret number value", 2)
end
local SECRET = { __lt = SecretError, __le = SecretError, __eq = SecretError, __add = SecretError, __sub = SecretError,
	__mul = SecretError, __div = SecretError, __tostring = function() return "<secret number>" end }

function FakeWoW.Secret(value)
	return setmetatable({ value = value }, SECRET)
end

-- A colour the client picked from secret input: GetRGB gives secret numbers, so addon code can only
-- pass it on (SetTextColor), never read or compare it.
local SECRET_COLOR = {}
SECRET_COLOR.__index = SECRET_COLOR
function SECRET_COLOR:GetRGB()
	return FakeWoW.Secret(self.color.r), FakeWoW.Secret(self.color.g), FakeWoW.Secret(self.color.b)
end

function FakeWoW.SecretColor(color)
	return setmetatable({ color = color }, SECRET_COLOR)
end

-- For tests only: the colour behind a secret colour (a plain colour is returned as it is).
function FakeWoW.Reveal(color)
	if getmetatable(color) == SECRET_COLOR then return color.color end
	return color
end

function FakeWoW.Install(world)
	local items, bags = world.items or {}, world.bags or {}
	FakeWoW.requested = {}

	NUM_BAG_SLOTS = 4
	ITEM_SPELL_TRIGGER_ONUSE = "Use:"

	C_TooltipInfo = {
		GetItemByID = function(itemID)
			local item = items[itemID]
			if not item then return { lines = { { leftText = "Retrieving item information" } } } end
			local lines = { { leftText = item.name } }
			if item.effect and not item.effectLoading then lines[2] = { leftText = "Use: " .. item.effect } end
			return { lines = lines }
		end,
	}

	InCombatLockdown = function() return world.combat or false end

	local health, mana = world.health or { 50, 100 }, world.mana or { 50, 100 }
	UnitHealth = function() return FakeWoW.Secret(health[1]) end
	UnitHealthMax = function() return health[2] end
	UnitPower = function(_, powerType)
		assert(powerType == 0)
		return world.secretMana and FakeWoW.Secret(mana[1]) or mana[1]
	end
	UnitPowerMax = function(_, powerType) assert(powerType == 0); return mana[2] end
	issecretvalue = function(v) return getmetatable(v) == SECRET end

	Enum = { PowerType = { Mana = 0 }, LuaCurveType = { Step = 1 } }
	C_CurveUtil = {
		CreateColorCurve = function()
			local curve = { points = {} }
			function curve:SetType(t) self.type = t end
			function curve:AddPoint(x, color) table.insert(self.points, { x = x, color = color }) end
			-- Step: the colour of the last point at or below x.
			function curve:Evaluate(x)
				local color
				for _, p in ipairs(self.points) do if x >= p.x then color = p.color end end
				return FakeWoW.SecretColor(color)
			end
			return curve
		end,
	}
	local function Percent(pair) return pair[2] == 0 and 0 or pair[1] / pair[2] end
	UnitHealthPercent = function(unit, _, curve)
		assert(unit == "player")
		return curve:Evaluate(Percent(health))
	end
	UnitPowerPercent = function(unit, powerType, _, curve)
		assert(unit == "player" and powerType == 0)
		return curve:Evaluate(Percent(mana))
	end

	UnitLevel = function(unit)
		assert(unit == "player")
		return world.level or 60
	end

	C_Container = {
		GetContainerNumSlots = function(bag)
			return bags[bag] and bags[bag].size or 0
		end,
		GetContainerItemInfo = function(bag, slot)
			local content = bags[bag] and bags[bag][slot]
			if not content then return nil end
			local item = items[content.itemID]
			return { itemID = content.itemID, stackCount = content.count, itemName = item.name, iconFileID = item.icon, quality = item.quality }
		end,
	}

	C_PlayerInfo = {
		CanUseItem = function(itemID)
			local item = items[itemID]
			return item ~= nil and not item.uncached and not item.unusable
		end,
	}
	GetInventoryItemID = function(unit, slot)
		assert(unit == "player")
		return world.equipped and world.equipped[slot] or nil
	end

	C_Item = {
		GetItemInfoInstant = function(itemID)
			local item = items[itemID]
			if not item then return nil end
			return itemID, "", "", "", item.icon, item.classID, item.subClassID
		end,
		GetItemInfo = function(itemID)
			local item = items[itemID]
			if not item or item.uncached then return nil end
			return item.name, "link", item.quality or 1, item.itemLevel, item.minLevel
		end,
		GetItemSpell = function() return nil end,
		RequestLoadItemDataByID = function(itemID)
			table.insert(FakeWoW.requested, itemID)
		end,
	}
end

function FakeWoW.Uninstall()
	NUM_BAG_SLOTS, C_Container, C_Item, UnitLevel = nil, nil, nil, nil
	C_TooltipInfo, ITEM_SPELL_TRIGGER_ONUSE, InCombatLockdown = nil, nil, nil
	UnitHealth, UnitHealthMax, UnitPower, UnitPowerMax = nil, nil, nil, nil
	issecretvalue, Enum, C_CurveUtil, UnitHealthPercent, UnitPowerPercent = nil, nil, nil, nil, nil
	C_PlayerInfo, GetInventoryItemID = nil, nil
end

-- Shared fixture data.
FakeWoW.BREAD = {
	name = "Bread", icon = 101, classID = 0, subClassID = 5, itemLevel = 5, minLevel = 1,
	effect = "Restores 61.2 health over 18 sec.  Must remain seated while eating.",
}
FakeWoW.WATER = {
	name = "Water", icon = 102, classID = 0, subClassID = 5, itemLevel = 15, minLevel = 5,
	effect = "Restores 436.8 mana over 21 sec.  Must remain seated while drinking.",
}
FakeWoW.POTION = { name = "Potion", icon = 103, classID = 0, subClassID = 1, itemLevel = 10, minLevel = 1 }
-- The client's consumable subclasses for elixirs (2), flasks (3) and scrolls (4).
FakeWoW.ELIXIR = { name = "Elixir", icon = 108, classID = 0, subClassID = 2, itemLevel = 10, minLevel = 1 }
FakeWoW.FLASK = { name = "Flask", icon = 109, classID = 0, subClassID = 3, itemLevel = 10, minLevel = 1 }
FakeWoW.SCROLL = { name = "Scroll", icon = 110, classID = 0, subClassID = 4, itemLevel = 10, minLevel = 1 }
FakeWoW.FEAST = { name = "Feast", icon = 104, classID = 0, subClassID = 5, itemLevel = 55, minLevel = 45 }
FakeWoW.MACE = { name = "Mace", icon = 105, quality = 2, classID = 2, subClassID = 4, itemLevel = 20, minLevel = 1 }
FakeWoW.DAGGER = { name = "Dagger", icon = 106, quality = 1, classID = 2, subClassID = 15, itemLevel = 20, minLevel = 1 }
FakeWoW.SHIELD = { name = "Shield", icon = 107, quality = 1, classID = 4, subClassID = 6, itemLevel = 20, minLevel = 1 }

return FakeWoW
