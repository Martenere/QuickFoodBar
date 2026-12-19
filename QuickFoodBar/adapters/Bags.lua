-- Read the player's bags through the WoW API. Returns plain slot tables for core/.
local _, ns = ...

local Bags = {}
ns.Bags = Bags

-- An item's level and required level, or nil while the client does not have its data; then a load
-- is asked for (GET_ITEM_INFO_RECEIVED follows).
function Bags.ItemInfo(itemID)
	local _, _, _, itemLevel, minLevel = C_Item.GetItemInfo(itemID)
	if not itemLevel then C_Item.RequestLoadItemDataByID(itemID) end
	return itemLevel, minLevel
end

-- Slot: { itemID, count, name, icon, quality, classID, subClassID, itemLevel, minLevel }
-- wanted (optional): wanted(slot) is true for the slots the caller needs in full; it sees every field
-- but itemLevel and minLevel. Only those slots read itemLevel and minLevel (nil until the client has
-- the item data: Scan asks for it then), so gear and trade goods never make the client load
-- anything. Without `wanted`, every slot.
function Bags.Scan(wanted)
	local slots = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				-- Class and subclass come from the client's static data: they need no load.
				local _, _, _, _, icon, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
				local entry = {
					itemID = info.itemID,
					count = info.stackCount or 1,
					name = info.itemName,
					icon = info.iconFileID or icon,
					quality = info.quality,
					classID = classID,
					subClassID = subClassID,
				}
				if not wanted or wanted(entry) then entry.itemLevel, entry.minLevel = Bags.ItemInfo(info.itemID) end
				slots[#slots + 1] = entry
			end
		end
	end
	return slots
end
