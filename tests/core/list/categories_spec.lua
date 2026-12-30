local Addon = require("tests.helpers.addon")

describe("Categories", function()
	local Categories = Addon.Load({ "Categories" }).Categories

	it("finds a category by key", function()
		assert.equals(Categories.FOOD, Categories.Get("food"))
		assert.is_nil(Categories.Get("unknown"))
	end)

	it("matches food and drink", function()
		assert.is_true(Categories.Matches(Categories.FOOD, { classID = 0, subClassID = 5 }))
	end)

	it("does not match other consumables", function()
		assert.is_false(Categories.Matches(Categories.FOOD, { classID = 0, subClassID = 1 }))
		assert.is_false(Categories.Matches(Categories.FOOD, { classID = 2, subClassID = 5 }))
	end)
end)

describe("buff categories", function()
	local Buffs = require("tests.helpers.buffs")
	local ns = Addon.Load({ "BuffItems", "Categories" })
	local Categories = ns.Categories

	-- An item for each thing the category matches: every subclass, or every listed ID.
	local function Samples(category)
		local samples = {}
		for id in pairs(category.ids or {}) do
			samples[#samples + 1] = { itemID = id, classID = Buffs.OTHER.classID, subClassID = Buffs.OTHER.subClassID }
		end
		for subClassID in pairs(category.subClasses or {}) do
			samples[#samples + 1] = { itemID = 1, classID = category.classID, subClassID = subClassID }
		end
		if category.subClassID then samples[#samples + 1] = { itemID = 1, classID = category.classID, subClassID = category.subClassID } end
		return samples
	end

	it("match the items of their subclasses or IDs, and each item matches one category only", function()
		for _, category in ipairs(Categories.list) do
			local samples = Samples(category)
			assert.truthy(#samples > 0, category.key .. " matches nothing")
			for _, item in ipairs(samples) do
				assert.is_true(Categories.Of(item) == category, category.key)
				local matches = 0
				for _, other in ipairs(Categories.list) do
					if Categories.Matches(other, item) then matches = matches + 1 end
				end
				assert.equals(1, matches)
			end
		end
	end)

	it("leave potions, bandages and unlisted other consumables out", function()
		local POTION, BANDAGE = 1, 7
		assert.is_nil(Categories.Of({ itemID = 1, classID = 0, subClassID = POTION }))
		assert.is_nil(Categories.Of({ itemID = 1, classID = 0, subClassID = BANDAGE }))
		assert.is_nil(Categories.Of({ itemID = 1, classID = Buffs.OTHER.classID, subClassID = Buffs.OTHER.subClassID }))
	end)

	it("carry a key and a label for their pill", function()
		local seen = {}
		for _, category in ipairs(Categories.list) do
			assert.equals("string", type(category.label))
			assert.is_nil(seen[category.key])
			seen[category.key] = true
		end
	end)
end)

describe("the generated camp and weapon IDs", function()
	local items = Addon.Load({ "BuffItems" }).BuffItems

	it("name the client they came from, and hold at least one item per list", function()
		assert.equals("string", type(items.client))
		local lists = 0
		for kind, list in pairs(items) do
			if type(list) == "table" then
				lists = lists + 1
				assert.truthy(next(list), kind .. " is empty")
			end
		end
		assert.truthy(lists > 0)
	end)

	it("list every ID once", function()
		local lists = {}
		for key, list in pairs(items) do
			if type(list) == "table" then lists[#lists + 1] = { key = key, ids = list } end
		end
		for _, list in ipairs(lists) do
			for id in pairs(list.ids) do
				for _, other in ipairs(lists) do
					if other ~= list then assert.is_nil(other.ids[id], id .. " is in " .. list.key .. " and " .. other.key) end
				end
			end
		end
	end)
end)

describe("how a buff category's effect is seen as active", function()
	local Categories = Addon.Load({ "BuffItems", "Categories" }).Categories

	it("is by the weapon or by the cooldown, never both", function()
		for _, category in ipairs(Categories.list) do
			assert.is_true(not (category.onWeapon and category.cooldown), category.key)
		end
	end)
end)

describe("which buff categories always close the list on use", function()
	local Categories = Addon.Load({ "BuffItems", "Categories" }).Categories

	it("is the camp items, placed with one more click", function()
		assert.is_true(Categories.Get("camp").closesOnUse)
	end)

	it("is no category that goes on a weapon: there the weapon decides", function()
		for _, category in ipairs(Categories.list) do
			if category.onWeapon then assert.is_nil(category.closesOnUse, category.key) end
		end
	end)
end)

describe("the option that turns a buff category off", function()
	local Buffs = require("tests.helpers.buffs")
	local ns = Addon.Load({ "BuffItems", "Categories", "Options" })

	it("is named by every buff category, each its own, and is on by default", function()
		local seen = {}
		for _, category in ipairs(Buffs.Categories(ns)) do
			assert.equals("string", type(category.option), category.key)
			assert.is_nil(seen[category.option], category.option)
			seen[category.option] = true
			assert.is_true(ns.Options.DEFAULTS[category.option], category.option)
		end
	end)

	it("is not there for food and drink", function()
		assert.is_nil(ns.Categories.FOOD.option)
	end)
end)
