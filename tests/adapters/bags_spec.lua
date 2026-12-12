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
			{ itemID = 1, count = 5, name = "Bread", icon = 101, classID = 0, subClassID = 5 },
			{ itemID = 2, count = 1, name = "Water", icon = 102, classID = 0, subClassID = 5 },
		}, Bags.Scan())
		FakeWoW.Uninstall()
	end)
end)
