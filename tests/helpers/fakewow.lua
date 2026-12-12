-- Fake WoW bag and item API for specs.
--
-- FakeWoW.Install({
--   items = { [itemID] = { name, icon, classID, subClassID } },
--   bags  = { [bagID] = { size = 16, [slot] = { itemID, count } } },
-- })
local FakeWoW = {}

function FakeWoW.Install(world)
	local items, bags = world.items or {}, world.bags or {}

	NUM_BAG_SLOTS = 4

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
	}
end

function FakeWoW.Uninstall()
	NUM_BAG_SLOTS, C_Container, C_Item = nil, nil, nil
end

-- Shared fixture data.
FakeWoW.BREAD = { name = "Bread", icon = 101, classID = 0, subClassID = 5 }
FakeWoW.WATER = { name = "Water", icon = 102, classID = 0, subClassID = 5 }
FakeWoW.POTION = { name = "Potion", icon = 103, classID = 0, subClassID = 1 }

return FakeWoW
