local Addon = require("tests.helpers.addon")

describe("Categories", function()
	local Categories = Addon.Load({ "core/Categories.lua" }).Categories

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
