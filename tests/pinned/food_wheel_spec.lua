-- PINNED: core behaviour of the food list. Change only when the user asks.
-- The fixtures live here, so editing shared helpers cannot change what this file pins.
local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")

local BREAD = {
	name = "Bread", icon = 101, classID = 0, subClassID = 5, itemLevel = 5, minLevel = 1,
	effect = "Restores 61.2 health over 18 sec.  Must remain seated while eating.",
}
local WATER = {
	name = "Water", icon = 102, classID = 0, subClassID = 5, itemLevel = 15, minLevel = 5,
	effect = "Restores 436.8 mana over 21 sec.  Must remain seated while drinking.",
}
local POTION = { name = "Potion", icon = 103, classID = 0, subClassID = 1, itemLevel = 10, minLevel = 1 }
local FEAST = { name = "Feast", icon = 104, classID = 0, subClassID = 5, itemLevel = 55, minLevel = 45 }

local function FakeView()
	return {
		shown = false,
		Render = function(self, entries, category) self.entries, self.category = entries, category end,
		Show = function(self) self.shown = true end,
		Hide = function(self) self.shown = false end,
		HideNow = function(self) self.shown, self.hiddenNow = false, true end,
		IsShown = function(self) return self.shown end,
	}
end

local function Names(entries)
	local names = {}
	for i, e in ipairs(entries) do names[i] = e.name .. " x" .. e.count end
	return names
end

describe("food list", function()
	local ns, view

	before_each(function()
		ns = Addon.Load(Addon.LogicFiles())
		view = FakeView()
		ns.App.Init(view)
		FakeWoW.Install({
			level = 30,
			items = { [1] = BREAD, [2] = WATER, [3] = POTION, [4] = FEAST },
			bags = {
				[0] = { size = 16, [1] = { itemID = 1, count = 20 }, [2] = { itemID = 2, count = 1 }, [3] = { itemID = 3, count = 2 } },
				[1] = { size = 10, [5] = { itemID = 1, count = 5 }, [6] = { itemID = 4, count = 2 } },
			},
		})
	end)

	it("shows usable food in the bags, one entry per item, highest item level first", function()
		ns.App.OnBinding("down")
		assert.is_true(view.shown)
		assert.same({ "Water x1", "Bread x25" }, Names(view.entries))
		assert.equals("food", view.category.key)
	end)

	it("shows a short effect summary under each item by default", function()
		ns.App.OnBinding("down")
		for i, item in ipairs({ WATER, BREAD }) do
			local summary = ns.Effect.Short(ns.Effect.Parse(item.effect))
			assert.truthy(summary and summary ~= item.effect, "no short summary for " .. item.name)
			assert.equals(summary, view.entries[i].detail)
		end
	end)

	it("shows the full effect text when the option is on", function()
		ns.Options.Init({ fullEffectText = true })
		ns.App.OnBinding("down")
		assert.equals(WATER.effect, view.entries[1].detail)
	end)

	it("hides food above the player level", function()
		ns.App.OnBinding("down")
		for _, entry in ipairs(view.entries) do
			assert.truthy(entry.name ~= "Feast", "Feast needs level 45")
		end
	end)

	it("refreshes an open list when missing item data arrives", function()
		FakeWoW.Install({
			items = { [1] = { name = "Bread", icon = 101, classID = 0, subClassID = 5, uncached = true } },
			bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 } } },
		})
		ns.App.OnBinding("down")
		FakeWoW.Install({ items = { [1] = WATER }, bags = { [0] = { size = 16, [1] = { itemID = 1, count = 3 } } } })
		ns.App.OnItemDataLoaded()
		assert.same({ "Water x3" }, Names(view.entries))
	end)

	it("does not refresh when no item data is missing", function()
		ns.App.OnBinding("down")
		view.entries = nil
		ns.App.OnItemDataLoaded()
		assert.is_nil(view.entries)
	end)

	it("does not open in combat", function()
		FakeWoW.Install({ combat = true })
		ns.App.OnBinding("down")
		assert.is_false(view.shown)
		assert.is_nil(view.entries)
	end)

	it("closes at once when combat starts", function()
		ns.App.OnBinding("down")
		ns.App.OnCombatStart()
		assert.is_true(view.hiddenNow)
	end)

	it("hides the list when the key is released", function()
		ns.App.OnBinding("down")
		ns.App.OnBinding("up")
		assert.is_false(view.shown)
	end)

	it("shows an empty list when there is no food", function()
		FakeWoW.Install({ bags = { [0] = { size = 16 } } })
		ns.App.OnBinding("down")
		assert.is_true(view.shown)
		assert.same({}, view.entries)
	end)

	it("refreshes an open list when the bags change", function()
		ns.App.OnBinding("down")
		FakeWoW.Install({ items = { [2] = WATER }, bags = { [0] = { size = 16, [1] = { itemID = 2, count = 3 } } } })
		ns.App.OnBagsChanged()
		assert.same({ "Water x3" }, Names(view.entries))
	end)

	it("does not render a closed list when the bags change", function()
		ns.App.OnBagsChanged()
		assert.is_nil(view.entries)
	end)

	it("declares a hold keybind that calls the global handler", function()
		local xml = io.open(Addon.ROOT .. "Bindings.xml"):read("*a")
		assert.truthy(xml:find('name="CONSUMABLEWHEEL_OPEN"', 1, true))
		assert.truthy(xml:find('runOnUp="true"', 1, true))
		assert.truthy(xml:find("ConsumableWheel_OnBinding(keystate)", 1, true))
	end)

	it("opens on key down and closes on key up through the global handler", function()
		FakeUI.Install()
		local addon = Addon.Load(Addon.LoadFiles())
		local list = addon.App.view

		ConsumableWheel_OnBinding("down")
		local shown, first = list:IsShown(), list.rows[1].Name:GetText()
		ConsumableWheel_OnBinding("up")
		local closed = not list:IsShown()
		FakeUI.Uninstall()

		assert.is_true(shown)
		assert.equals("Water", first)
		assert.is_true(closed)
	end)
end)
