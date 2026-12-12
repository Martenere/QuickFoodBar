-- Turn bag slots into wheel entries. Pure Lua: no WoW API.
--
-- Slot:  { itemID, count, name, icon, quality, classID, subClassID, itemLevel, minLevel }
-- Entry: { itemID, count, name, icon, quality, itemLevel }
local _, ns = ...

local Inventory = {}
ns.Inventory = Inventory

-- Highest item level first (strongest food at the top of the wheel). Then by name, then itemID.
-- Items with no item level or no name yet (data not loaded) go after the others.
local function Order(a, b)
	if a.itemLevel ~= b.itemLevel then
		if a.itemLevel and b.itemLevel then return a.itemLevel > b.itemLevel end
		return a.itemLevel ~= nil
	end
	if a.name and b.name and a.name ~= b.name then return a.name < b.name end
	if (a.name == nil) ~= (b.name == nil) then return a.name ~= nil end
	return a.itemID < b.itemID
end

-- The player can use the item. Unknown required level counts as usable.
local function Usable(slot, playerLevel)
	return not (playerLevel and slot.minLevel and slot.minLevel > playerLevel)
end

-- Collect the usable slots in the category. One entry per item, with stacks summed.
-- playerLevel: nil skips the level check.
function Inventory.Collect(slots, category, playerLevel)
	local entries, byID = {}, {}
	for _, slot in ipairs(slots) do
		if ns.Categories.Matches(category, slot) and Usable(slot, playerLevel) then
			local entry = byID[slot.itemID]
			if entry then
				entry.count = entry.count + slot.count
				entry.name = entry.name or slot.name
				entry.itemLevel = entry.itemLevel or slot.itemLevel
			else
				entry = {
					itemID = slot.itemID, count = slot.count, name = slot.name, icon = slot.icon,
					quality = slot.quality, itemLevel = slot.itemLevel,
				}
				byID[slot.itemID] = entry
				entries[#entries + 1] = entry
			end
		end
	end
	table.sort(entries, Order)
	return entries
end
