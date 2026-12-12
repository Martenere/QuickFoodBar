local Addon = require("tests.helpers.addon")

describe("Groups", function()
	local Groups = Addon.Load({ "core/Groups.lua" }).Groups

	local function E(name, kind, bonus) return { name = name, kind = kind, bonus = bonus } end
	local function Names(entries)
		local out = {}
		for i, e in ipairs(entries) do out[i] = e.name end
		return out
	end

	local list = { E("Dumplings", "food", true), E("Dew", "drink"), E("Quail", "food"), E("Milk", "drink") }

	it("calls mana without health a drink, all else food", function()
		assert.equals("drink", Groups.Kind({ mana = 437 }))
		assert.equals("food", Groups.Kind({ health = 61 }))
		assert.equals("food", Groups.Kind({ health = 61, mana = 61 }))
		assert.equals("food", Groups.Kind(nil))
	end)

	it("filters by tab and keeps the order", function()
		assert.same({ "Dumplings", "Dew", "Quail", "Milk" }, Names(Groups.Filter(list, "all")))
		assert.same({ "Dumplings", "Quail" }, Names(Groups.Filter(list, "food")))
		assert.same({ "Dew", "Milk" }, Names(Groups.Filter(list, "drink")))
	end)

	it("counts entries per tab", function()
		assert.same({ all = 4, food = 2, drink = 2 }, Groups.Counts(list))
	end)
end)
