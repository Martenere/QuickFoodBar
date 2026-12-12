local Addon = require("tests.helpers.addon")

describe("Inventory.Collect", function()
	local ns = Addon.Load({ "core/Categories.lua", "core/Inventory.lua" })
	local Collect, FOOD = ns.Inventory.Collect, ns.Categories.FOOD

	local function food(itemID, count, name)
		return { itemID = itemID, count = count, name = name, icon = itemID * 10, classID = 0, subClassID = 5 }
	end

	it("returns no entries for empty bags", function()
		assert.same({}, Collect({}, FOOD))
	end)

	it("keeps only items in the category", function()
		local potion = { itemID = 9, count = 1, name = "Potion", classID = 0, subClassID = 1 }
		assert.same({ { itemID = 1, count = 2, name = "Bread", icon = 10 } }, Collect({ potion, food(1, 2, "Bread") }, FOOD))
	end)

	it("keeps the item quality", function()
		local slot = food(1, 1, "Bread")
		slot.quality = 2
		assert.equals(2, Collect({ slot }, FOOD)[1].quality)
	end)

	it("sums stacks of the same item", function()
		local entries = Collect({ food(1, 20, "Bread"), food(1, 5, "Bread") }, FOOD)
		assert.equals(1, #entries)
		assert.equals(25, entries[1].count)
	end)

	it("sorts by name, then unnamed items by itemID", function()
		local entries = Collect({ food(7, 1, nil), food(2, 1, "Water"), food(3, 1, "Apple"), food(5, 1, nil) }, FOOD)
		local ids = {}
		for i, e in ipairs(entries) do ids[i] = e.itemID end
		assert.same({ 3, 2, 5, 7 }, ids)
	end)

	it("takes the name from a later slot when the first has none", function()
		assert.equals("Bread", Collect({ food(1, 1, nil), food(1, 1, "Bread") }, FOOD)[1].name)
	end)
end)

describe("Inventory.Collect order and level", function()
	local ns = Addon.Load({ "core/Categories.lua", "core/Inventory.lua" })
	local Collect, FOOD = ns.Inventory.Collect, ns.Categories.FOOD

	local function food(itemID, name, itemLevel, minLevel)
		return { itemID = itemID, count = 1, name = name, classID = 0, subClassID = 5, itemLevel = itemLevel, minLevel = minLevel }
	end

	local function ids(entries)
		local result = {}
		for i, e in ipairs(entries) do result[i] = e.itemID end
		return result
	end

	it("puts the highest item level first", function()
		assert.same({ 2, 3, 1 }, ids(Collect({ food(1, "A", 5), food(2, "B", 45), food(3, "C", 25) }, FOOD)))
	end)

	it("sorts equal item levels by name", function()
		assert.same({ 2, 1 }, ids(Collect({ food(1, "Water", 25), food(2, "Bread", 25) }, FOOD)))
	end)

	it("puts items with no item level yet last", function()
		assert.same({ 2, 1 }, ids(Collect({ food(1, "A", nil), food(2, "B", 5) }, FOOD)))
	end)

	it("hides items above the player level", function()
		assert.same({ 1, 2 }, ids(Collect({ food(1, "A", 15, 5), food(2, "B", 15, 10), food(3, "C", 15, 11) }, FOOD, 10)))
	end)

	it("keeps items with an unknown required level", function()
		assert.same({ 1 }, ids(Collect({ food(1, "A", nil, nil) }, FOOD, 10)))
	end)

	it("skips the level check without a player level", function()
		assert.same({ 1 }, ids(Collect({ food(1, "A", 15, 60) }, FOOD)))
	end)
end)
