-- Read the player's bags through the WoW API. Returns plain slot tables for core/.
local _, ns = ...

local Bags = {}
ns.Bags = Bags

-- Slot: { itemID, count, name, icon, quality, classID, subClassID, itemLevel, minLevel }
-- itemLevel and minLevel are nil until the client has the item data; Scan asks for it then.
function Bags.Scan()
	local slots = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				local _, _, _, _, icon, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
				local _, _, _, itemLevel, minLevel = C_Item.GetItemInfo(info.itemID)
				if not itemLevel then C_Item.RequestLoadItemDataByID(info.itemID) end
				slots[#slots + 1] = {
					itemID = info.itemID,
					count = info.stackCount or 1,
					name = info.itemName,
					icon = info.iconFileID or icon,
					quality = info.quality,
					classID = classID,
					subClassID = subClassID,
					itemLevel = itemLevel,
					minLevel = minLevel,
				}
			end
		end
	end
	return slots
end
