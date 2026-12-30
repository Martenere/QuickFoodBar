-- Item categories the list can show. Pure Lua: no WoW API.
-- A category matches by class and subclass (`subClassID`, or a set `subClasses`), or by a set of item
-- IDs (`ids`). A category with `buff` is a group under the Buffs pill, outside "All": its key is the
-- kind of its entries and its label the group's heading; `option`: the Options key that turns it
-- off (a default in Options, a row in SettingsPanel.BUFF_KINDS); `onWeapon`: its items go on an
-- equipped weapon; `cooldown`: its items' effect is there while their cooldown runs; `closesOnUse`:
-- using one of its items always closes the list, as the client may ask for one more click (where to
-- place it).
-- Add a category to Categories.list.
local _, ns = ...

local Categories = {}
ns.Categories = Categories

-- Enum.ItemClass.Consumable and Enum.ItemConsumableSubclass values.
local CONSUMABLE = 0
local ELIXIR, FLASK, SCROLL, FOOD_AND_DRINK = 2, 3, 4, 5

local generated = ns.BuffItems or {}

Categories.FOOD = { key = "food", label = "Food & Drink", classID = CONSUMABLE, subClassID = FOOD_AND_DRINK }

-- Food and drink first: an item belongs to the first category it matches.
Categories.list = {
	Categories.FOOD,
	{ key = "elixir", label = "Elixirs", buff = true, option = "buffElixir", classID = CONSUMABLE, subClasses = { [ELIXIR] = true, [FLASK] = true } },
	{ key = "scroll", label = "Scrolls", buff = true, option = "buffScroll", classID = CONSUMABLE, subClasses = { [SCROLL] = true } },
	{ key = "weapon", label = "Weapon", buff = true, option = "buffWeapon", onWeapon = true, ids = generated.weapon or {} },
	{ key = "camp", label = "Camp", buff = true, option = "buffCamp", cooldown = true, closesOnUse = true, ids = generated.camp or {} },
}

function Categories.Get(key)
	for _, category in ipairs(Categories.list) do
		if category.key == key then return category end
	end
end

-- item: { itemID, classID, subClassID }.
function Categories.Matches(category, item)
	if category.ids then return category.ids[item.itemID] == true end
	if item.classID ~= category.classID then return false end
	if category.subClasses then return category.subClasses[item.subClassID] == true end
	return item.subClassID == category.subClassID
end

-- The item's category, or nil.
function Categories.Of(item)
	for _, category in ipairs(Categories.list) do
		if Categories.Matches(category, item) then return category end
	end
end
