local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

describe("Items.EffectText", function()
	local Items = Addon.Load({ "adapters/Items.lua" }).Items

	it("returns the Use: line without the prefix", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD } })
		assert.equals(FakeWoW.BREAD.effect, Items.EffectText(1))
		FakeWoW.Uninstall()
	end)

	it("lists every tooltip line, and nil while the item loads", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD } })
		assert.same({ "Bread", "Use: " .. FakeWoW.BREAD.effect }, Items.TooltipLines(1))
		local requested
		C_TooltipInfo.GetItemByID = function() return { lines = {} } end
		C_Item.RequestLoadItemDataByID = function(id) requested = id end
		assert.is_nil(Items.TooltipLines(1))
		assert.equals(1, requested)
		FakeWoW.Uninstall()
	end)

	it("drops only the one space after Use:, so a hole left by loading data stays visible", function()
		FakeWoW.Install({ items = { [1] = { name = "Fish", effect = " If you spend at least 10 sec eating" } } })
		assert.equals(" If you spend at least 10 sec eating", Items.EffectText(1))
		FakeWoW.Uninstall()
	end)

	it("gives the item's icon", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD } })
		C_Item.GetItemIconByID = function(id) return id == 1 and 101 or nil end
		assert.equals(101, Items.Icon(1))
		FakeWoW.Uninstall()
	end)

	it("returns nil for an item without a Use: line", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.POTION } })
		assert.is_nil(Items.EffectText(1))
		FakeWoW.Uninstall()
	end)
end)
