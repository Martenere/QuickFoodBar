-- Sample items for the buff categories (Categories.list): one per category, made from what the
-- category matches, so a new category or a new generated ID list needs no change in the specs.
local Buffs = {}

Buffs.OTHER = { classID = 0, subClassID = 8 } -- where the client keeps the items a category lists by ID

local function Lowest(set)
	local lowest
	for key in pairs(set) do
		if not lowest or key < lowest then lowest = key end
	end
	return lowest
end

-- The buff categories, in list order.
function Buffs.Categories(ns)
	local out = {}
	for _, category in ipairs(ns.Categories.list) do
		if category.buff then out[#out + 1] = category end
	end
	return out
end

-- Returns items ({ [itemID] = item }, for FakeWoW.Install) and ids ({ [category.key] = itemID }).
-- A category that matches by subclass gets an ID from `firstID` (default 9000) on.
function Buffs.Items(ns, firstID)
	local items, ids, nextID = {}, {}, firstID or 9000
	for _, category in ipairs(Buffs.Categories(ns)) do
		local id, classID, subClassID
		if category.ids then
			id, classID, subClassID = Lowest(category.ids), Buffs.OTHER.classID, Buffs.OTHER.subClassID
		else
			id, nextID = nextID, nextID + 1
			classID, subClassID = category.classID, Lowest(category.subClasses)
		end
		items[id] = { name = category.label .. " item", icon = id, classID = classID, subClassID = subClassID,
			itemLevel = 10, minLevel = 1 }
		ids[category.key] = id
	end
	return items, ids
end

-- A list entry of the category, as App.Entries makes it. fields (optional): more fields.
function Buffs.Entry(category, itemID, fields)
	local entry = { itemID = itemID, count = 1, name = category.label .. " item", icon = 1, kind = category.key,
		group = category.label, buff = true }
	for k, v in pairs(fields or {}) do entry[k] = v end
	return entry
end

return Buffs
