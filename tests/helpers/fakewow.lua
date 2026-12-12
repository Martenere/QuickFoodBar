-- Fake WoW bag, item and player API for specs.
--
-- FakeWoW.Install({
--   level = 60, combat = false, health = { 100, 100 }, mana = { 50, 100 },  -- { current, max }
--   items = { [itemID] = { name, icon, quality, classID, subClassID, itemLevel, minLevel, effect, uncached } },
--   bags  = { [bagID] = { size = 16, [slot] = { itemID, count } } },
-- })
-- An item with uncached = true has no GetItemInfo data yet. effect: its "Use:" text.
local FakeWoW = {}

function FakeWoW.Install(world)
	local items, bags = world.items or {}, world.bags or {}
	FakeWoW.requested = {}

	NUM_BAG_SLOTS = 4
	ITEM_SPELL_TRIGGER_ONUSE = "Use:"

	C_TooltipInfo = {
		GetItemByID = function(itemID)
			local item = items[itemID]
			local lines = { { leftText = item.name } }
			if item.effect then lines[2] = { leftText = "Use: " .. item.effect } end
			return { lines = lines }
		end,
	}

	InCombatLockdown = function() return world.combat or false end

	local health, mana = world.health or { 50, 100 }, world.mana or { 50, 100 }
	UnitHealth = function() return health[1] end
	UnitHealthMax = function() return health[2] end
	UnitPower = function(_, powerType) assert(powerType == 0); return mana[1] end
	UnitPowerMax = function(_, powerType) assert(powerType == 0); return mana[2] end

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

	C_Item = {
		GetItemInfoInstant = function(itemID)
			local item = items[itemID]
			return itemID, "", "", "", item.icon, item.classID, item.subClassID
		end,
		GetItemInfo = function(itemID)
			local item = items[itemID]
			if item.uncached then return nil end
			return item.name, "link", 1, item.itemLevel, item.minLevel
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
FakeWoW.FEAST = { name = "Feast", icon = 104, classID = 0, subClassID = 5, itemLevel = 55, minLevel = 45 }

return FakeWoW
