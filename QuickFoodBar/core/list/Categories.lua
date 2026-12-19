-- Item categories the wheel can show. Pure Lua: no WoW API.
-- Add a category (potions, bandages, ...) by adding an entry to Categories.list.
local _, ns = ...

local Categories = {}
ns.Categories = Categories

-- Enum.ItemClass.Consumable and Enum.ItemConsumableSubclass values.
local CONSUMABLE = 0
local FOOD_AND_DRINK = 5

Categories.FOOD = { key = "food", label = "Food & Drink", classID = CONSUMABLE, subClassID = FOOD_AND_DRINK }

Categories.list = { Categories.FOOD }

function Categories.Get(key)
	for _, category in ipairs(Categories.list) do
		if category.key == key then return category end
	end
end

function Categories.Matches(category, item)
	return item.classID == category.classID and item.subClassID == category.subClassID
end
