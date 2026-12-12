-- PINNED: core behaviour of the food wheel. Change only when the user asks.
local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

local function FakeView()
	return {
		shown = false,
		Render = function(self, entries, category) self.entries, self.category = entries, category end,
		Show = function(self) self.shown = true end,
		Hide = function(self) self.shown = false end,
		IsShown = function(self) return self.shown end,
	}
end

local function Names(entries)
	local names = {}
	for i, e in ipairs(entries) do names[i] = e.name .. " x" .. e.count end
	return names
end

describe("food wheel", function()
	local ns, view

	before_each(function()
		ns = Addon.Load({ "core/Categories.lua", "core/Inventory.lua", "core/Wheel.lua", "adapters/Bags.lua", "App.lua" })
		view = FakeView()
		ns.App.Init(view)
		FakeWoW.Install({
			items = { [1] = FakeWoW.BREAD, [2] = FakeWoW.WATER, [3] = FakeWoW.POTION },
			bags = {
				[0] = { size = 16, [1] = { itemID = 2, count = 1 }, [2] = { itemID = 1, count = 20 }, [3] = { itemID = 3, count = 2 } },
				[1] = { size = 10, [5] = { itemID = 1, count = 5 } },
			},
		})
	end)

	it("shows all food in the bags, one entry per item, sorted by name", function()
		ns.App.OnBinding("down")
		assert.is_true(view.shown)
		assert.same({ "Bread x25", "Water x1" }, Names(view.entries))
		assert.equals("food", view.category.key)
	end)

	it("hides the wheel when the key is released", function()
		ns.App.OnBinding("down")
		ns.App.OnBinding("up")
		assert.is_false(view.shown)
	end)

	it("shows an empty wheel when there is no food", function()
		FakeWoW.Install({ bags = { [0] = { size = 16 } } })
		ns.App.OnBinding("down")
		assert.is_true(view.shown)
		assert.same({}, view.entries)
	end)

	it("refreshes an open wheel when the bags change", function()
		ns.App.OnBinding("down")
		FakeWoW.Install({ items = { [2] = FakeWoW.WATER }, bags = { [0] = { size = 16, [1] = { itemID = 2, count = 3 } } } })
		ns.App.OnBagsChanged()
		assert.same({ "Water x3" }, Names(view.entries))
	end)

	it("does not render a closed wheel when the bags change", function()
		ns.App.OnBagsChanged()
		assert.is_nil(view.entries)
	end)

	it("declares a hold keybind that calls the global handler", function()
		local xml = io.open(Addon.ROOT .. "Bindings.xml"):read("*a")
		assert.truthy(xml:find('name="CONSUMABLEWHEEL_OPEN"', 1, true))
		assert.truthy(xml:find('runOnUp="true"', 1, true))
		assert.truthy(xml:find("ConsumableWheel_OnBinding(keystate)", 1, true))
		local main = io.open(Addon.ROOT .. "Main.lua"):read("*a")
		assert.truthy(main:find("function ConsumableWheel_OnBinding(keystate)", 1, true))
	end)
end)
