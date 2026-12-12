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
		local function Effect(...)
			local restores = {}
			for i, resource in ipairs({ ... }) do restores[i] = { resource = resource, amount = 61 } end
			return { restores = restores }
		end
		assert.equals("drink", Groups.Kind(Effect("mana")))
		assert.equals("food", Groups.Kind(Effect("health")))
		assert.equals("food", Groups.Kind(Effect("health", "mana")))
		assert.equals("food", Groups.Kind(nil))
	end)

	it("lets the seated clause decide: a drink that also heals stays a drink", function()
		local tea = { seated = "drinking", restores = { { resource = "health", amount = 30 }, { resource = "mana", amount = 57 } } }
		assert.equals("drink", Groups.Kind(tea))
		assert.equals("food", Groups.Kind({ seated = "eating", restores = { { resource = "mana", amount = 4240 } } }))
		assert.equals("drink", Groups.Kind({ seated = "drinking", restores = {} }))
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
