local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

describe("Items.EffectText", function()
	local Items = Addon.Load({ "adapters/Items.lua" }).Items

	it("returns the Use: line without the prefix", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD } })
		assert.equals(FakeWoW.BREAD.effect, Items.EffectText(1))
		FakeWoW.Uninstall()
	end)

	it("returns nil for an item without a Use: line", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.POTION } })
		assert.is_nil(Items.EffectText(1))
		FakeWoW.Uninstall()
	end)
end)
