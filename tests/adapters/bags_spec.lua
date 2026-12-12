local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

describe("Bags.Scan", function()
	local Bags = Addon.Load({ "adapters/Bags.lua" }).Bags

	it("returns no slots for empty bags", function()
		FakeWoW.Install({ bags = { [0] = { size = 16 } } })
		assert.same({}, Bags.Scan())
		FakeWoW.Uninstall()
	end)

	it("reads every bag from backpack to the last bag slot", function()
		FakeWoW.Install({
			items = { [1] = FakeWoW.BREAD, [2] = FakeWoW.WATER },
			bags = {
				[0] = { size = 16, [3] = { itemID = 1, count = 5 } },
				[4] = { size = 8, [8] = { itemID = 2, count = 1 } },
			},
		})
		assert.same({
			{ itemID = 1, count = 5, name = "Bread", icon = 101, classID = 0, subClassID = 5, itemLevel = 5, minLevel = 1 },
			{ itemID = 2, count = 1, name = "Water", icon = 102, classID = 0, subClassID = 5, itemLevel = 15, minLevel = 5 },
		}, Bags.Scan())
		FakeWoW.Uninstall()
	end)

	it("reads the item quality", function()
		local item = { name = "Bread", icon = 101, quality = 2, classID = 0, subClassID = 5, itemLevel = 5, minLevel = 1 }
		FakeWoW.Install({ items = { [1] = item }, bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 } } } })
		assert.equals(2, Bags.Scan()[1].quality)
		FakeWoW.Uninstall()
	end)

	it("asks the client for item data it does not have yet", function()
		local item = { name = "Bread", icon = 101, classID = 0, subClassID = 5, uncached = true }
		FakeWoW.Install({ items = { [1] = item }, bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 } } } })
		local slot = Bags.Scan()[1]
		assert.is_nil(slot.itemLevel)
		assert.same({ 1 }, FakeWoW.requested)
		FakeWoW.Uninstall()
	end)
end)
