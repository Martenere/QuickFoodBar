-- Read the player's bags through the WoW API. Returns plain slot tables for core/.
local _, ns = ...

local Bags = {}
ns.Bags = Bags

-- Slot: { itemID, count, name, icon, classID, subClassID }
function Bags.Scan()
	local slots = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				local _, _, _, _, icon, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
				slots[#slots + 1] = {
					itemID = info.itemID,
					count = info.stackCount or 1,
					name = info.itemName,
					icon = info.iconFileID or icon,
					classID = classID,
					subClassID = subClassID,
				}
			end
		end
	end
	return slots
end
