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

	it("are left out on request, so only food and drink has a category", function()
		for _, category in ipairs(Buffs.Categories(ns)) do
			for _, item in ipairs(Samples(category)) do assert.is_nil(Categories.Of(item, false)) end
		end
		assert.equals(Categories.FOOD, Categories.Of({ itemID = 1, classID = 0, subClassID = 5 }, false))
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
		for _, kind in ipairs({ "weapon", "camp" }) do assert.truthy(next(items[kind]), kind .. " is empty") end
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
