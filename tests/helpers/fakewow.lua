-- Fake WoW bag, item and player API for specs.
--
-- FakeWoW.Install({
--   level = 60,
--   items = { [itemID] = { name, icon, classID, subClassID, itemLevel, minLevel, uncached } },
--   bags  = { [bagID] = { size = 16, [slot] = { itemID, count } } },
-- })
-- An item with uncached = true has no GetItemInfo data yet.
local FakeWoW = {}

function FakeWoW.Install(world)
	local items, bags = world.items or {}, world.bags or {}
	FakeWoW.requested = {}

	NUM_BAG_SLOTS = 4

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
			return { itemID = content.itemID, stackCount = content.count, itemName = item.name, iconFileID = item.icon }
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
		RequestLoadItemDataByID = function(itemID)
			table.insert(FakeWoW.requested, itemID)
		end,
	}
end

function FakeWoW.Uninstall()
	NUM_BAG_SLOTS, C_Container, C_Item, UnitLevel = nil, nil, nil, nil
end

-- Shared fixture data.
FakeWoW.BREAD = { name = "Bread", icon = 101, classID = 0, subClassID = 5, itemLevel = 5, minLevel = 1 }
FakeWoW.WATER = { name = "Water", icon = 102, classID = 0, subClassID = 5, itemLevel = 15, minLevel = 5 }
FakeWoW.POTION = { name = "Potion", icon = 103, classID = 0, subClassID = 1, itemLevel = 10, minLevel = 1 }
FakeWoW.FEAST = { name = "Feast", icon = 104, classID = 0, subClassID = 5, itemLevel = 55, minLevel = 45 }

return FakeWoW
