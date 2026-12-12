local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

describe("App.Entries", function()
	local ns

	before_each(function()
		ns = Addon.Load(Addon.LogicFiles())
	end)

	it("marks entries whose effect gives a bonus", function()
		local feast = {
			name = "Feast", icon = 1, classID = 0, subClassID = 5, itemLevel = 45, minLevel = 1,
			effect = "Restores 874.8 health over 27 sec.  you will become well fed and gain 12 Stamina and Spirit for 15 min.",
		}
		FakeWoW.Install({
			items = { [1] = FakeWoW.BREAD, [2] = feast },
			bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 }, [2] = { itemID = 2, count = 1 } } },
		})
		local entries = ns.App.Entries()
		assert.equals("Feast", entries[1].name)
		assert.is_true(entries[1].bonus)
		assert.is_false(entries[2].bonus)
		FakeWoW.Uninstall()
	end)

	it("names the resource that must be full for the item to be wasted", function()
		FakeWoW.Install({
			items = { [1] = FakeWoW.BREAD, [2] = FakeWoW.WATER },
			bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 }, [2] = { itemID = 2, count = 1 } } },
		})
		local entries = ns.App.Entries()
		assert.equals("mana", entries[1].resource)
		assert.equals("health", entries[2].resource)
		FakeWoW.Uninstall()
	end)

	it("waits for effect text that is still loading, and refreshes an open list when it arrives", function()
		local loading = {}
		for k, v in pairs(FakeWoW.BREAD) do loading[k] = v end
		loading.effectLoading = true
		local shown, rendered = true, nil
		ns.App.Init({ Render = function(_, entries) rendered = entries end, Show = function() end, IsShown = function() return shown end })
		FakeWoW.Install({ items = { [1] = loading }, bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 } } } })

		ns.App.Open()
		assert.is_true(ns.App.waiting)
		assert.is_nil(rendered[1].detail)

		loading.effectLoading = nil
		ns.App.OnItemDataLoaded()
		assert.equals("61 HP (3/s)", rendered[1].detail)
		assert.is_false(ns.App.waiting)
		FakeWoW.Uninstall()
	end)
end)
