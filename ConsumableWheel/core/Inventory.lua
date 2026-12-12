-- Turn bag slots into wheel entries. Pure Lua: no WoW API.
--
-- Slot:  { itemID, count, name, icon, classID, subClassID }
-- Entry: { itemID, count, name, icon }
local _, ns = ...

local Inventory = {}
ns.Inventory = Inventory

-- Entries are sorted by name; items without a cached name go last, by itemID.
local function ByName(a, b)
	if a.name and b.name and a.name ~= b.name then return a.name < b.name end
	if (a.name == nil) ~= (b.name == nil) then return a.name ~= nil end
	return a.itemID < b.itemID
end

-- Collect the slots that match the category. One entry per item, with stacks summed.
function Inventory.Collect(slots, category)
	local entries, byID = {}, {}
	for _, slot in ipairs(slots) do
		if ns.Categories.Matches(category, slot) then
			local entry = byID[slot.itemID]
			if entry then
				entry.count = entry.count + slot.count
				entry.name = entry.name or slot.name
			else
				entry = { itemID = slot.itemID, count = slot.count, name = slot.name, icon = slot.icon }
				byID[slot.itemID] = entry
				entries[#entries + 1] = entry
			end
		end
	end
	table.sort(entries, ByName)
	return entries
end
