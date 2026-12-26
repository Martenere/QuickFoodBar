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

	-- The food, then one entry per category in `categories`.
	local function With(categories)
		local entries = { food[1], food[2] }
		for i, category in ipairs(categories) do entries[#entries + 1] = Buffs.Entry(category, 100 + i) end
		return entries
	end

	local function Keys(tabs)
		local keys = {}
		for i, tab in ipairs(tabs) do keys[i] = tab.key end
		return keys
	end

	it("keeps every buff kind out of All, in the list and in its count", function()
		local entries = With(Buffs.Categories(ns))
		assert.same(food, Groups.Filter(entries, "all"))
		assert.equals(#food, Groups.Counts(entries).all)
	end)

	it("filters each buff tab to its kind", function()
		local entries = With(Buffs.Categories(ns))
		for _, category in ipairs(Buffs.Categories(ns)) do
			local shown = Groups.Filter(entries, category.key)
			assert.equals(1, #shown)
			assert.equals(category.key, shown[1].kind)
		end
	end)

	it("shows a buff tab only while it has entries, after the food tabs, in category order", function()
		assert.same(Keys(Groups.TABS), Keys(Groups.Tabs(food)))
		for _, category in ipairs(Buffs.Categories(ns)) do
			local keys = Keys(Groups.Tabs(With({ category })))
			assert.equals(#Groups.TABS + 1, #keys)
			assert.equals(category.key, keys[#keys])
		end
		local all = Keys(Groups.Tabs(With(Buffs.Categories(ns))))
		for i, category in ipairs(Buffs.Categories(ns)) do assert.equals(category.key, all[#Groups.TABS + i]) end
	end)

	it("gives a buff tab its category's label", function()
		local category = Buffs.Categories(ns)[1]
		local tabs = Groups.Tabs(With({ category }))
		assert.equals(category.label, tabs[#tabs].label)
	end)
end)
