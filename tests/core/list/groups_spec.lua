local Addon = require("tests.helpers.addon")

describe("Groups", function()
	local Groups = Addon.Load({ "Groups" }).Groups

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

describe("Groups with buff entries", function()
	local Buffs = require("tests.helpers.buffs")
	local ns = Addon.Load({ "Categories", "Groups" })
	local Groups = ns.Groups
	local food = { { name = "Quail", kind = "food" }, { name = "Dew", kind = "drink" } }

	-- One entry per category in `categories`, in that order.
	local function BuffEntries(categories)
		local entries = {}
		for i, category in ipairs(categories) do entries[i] = Buffs.Entry(category, 100 + i) end
		return entries
	end

	-- The food, then `buffs`.
	local function With(buffs)
		local entries = { food[1], food[2] }
		for _, entry in ipairs(buffs) do entries[#entries + 1] = entry end
		return entries
	end

	it("shows the food tabs alone without buff entries", function()
		assert.same(Groups.TABS, Groups.Tabs(food))
	end)

	it("adds one tab after the food tabs for any mix of buff kinds", function()
		local categories = Buffs.Categories(ns)
		for _, mix in ipairs({ { categories[1] }, { categories[#categories] }, categories }) do
			local tabs = Groups.Tabs(With(BuffEntries(mix)))
			assert.equals(#Groups.TABS + 1, #tabs)
			for i, tab in ipairs(Groups.TABS) do assert.equals(tab, tabs[i]) end
			assert.is_true(tabs[#tabs].buff)
		end
	end)

	it("filters that tab to every buff entry, in the order given", function()
		local buffs = BuffEntries(Buffs.Categories(ns))
		local entries = With(buffs)
		local tabs = Groups.Tabs(entries)
		assert.same(buffs, Groups.Filter(entries, tabs[#tabs].key))
	end)

	it("keeps buff entries out of All, Food and Drink, in the lists and in their counts", function()
		local entries = With(BuffEntries(Buffs.Categories(ns)))
		local counts = Groups.Counts(entries)
		for _, tab in ipairs(Groups.TABS) do
			assert.same(Groups.Filter(food, tab.key), Groups.Filter(entries, tab.key))
			assert.equals(Groups.Counts(food)[tab.key], counts[tab.key])
		end
	end)

	it("counts the buff entries for their tab", function()
		local buffs = BuffEntries(Buffs.Categories(ns))
		local tabs = Groups.Tabs(With(buffs))
		assert.equals(#buffs, Groups.Counts(With(buffs))[tabs[#tabs].key])
	end)

	it("counts a food-only list as without the tab", function()
		assert.same({ all = 2, food = 1, drink = 1 }, Groups.Counts(food))
	end)
end)
