local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

describe("Items.EffectText", function()
	after_each(function() FakeWoW.Uninstall() end)

	local Items = Addon.Load({ "Items" }).Items

	it("returns the Use: line without the prefix", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD } })
		assert.equals(FakeWoW.BREAD.effect, Items.EffectText(1))
	end)

	it("lists every tooltip line, and nil while the item loads", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD } })
		assert.same({ "Bread", "Use: " .. FakeWoW.BREAD.effect }, Items.TooltipLines(1))
		local requested
		C_TooltipInfo.GetItemByID = function() return { lines = {} } end
		C_Item.RequestLoadItemDataByID = function(id) requested = id end
		assert.is_nil(Items.TooltipLines(1))
		assert.equals(1, requested)
	end)

	it("drops only the one space after Use:, so a hole left by loading data stays visible", function()
		FakeWoW.Install({ items = { [1] = { name = "Fish", effect = " If you spend at least 10 sec eating" } } })
		assert.equals(" If you spend at least 10 sec eating", Items.EffectText(1))
	end)

	it("gives the item's icon", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD } })
		C_Item.GetItemIconByID = function(id) return id == 1 and 101 or nil end
		assert.equals(101, Items.Icon(1))
	end)

	it("returns nil for an item without a Use: line", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.POTION } })
		assert.is_nil(Items.EffectText(1))
	end)
end)

describe("Items.CanUse", function()
	after_each(function() FakeWoW.Uninstall() end)

	local Items = Addon.Load({ "Items" }).Items

	it("is what the client says, and false while the item's data is not loaded", function()
		FakeWoW.Install({ items = {
			[1] = FakeWoW.BREAD,
			[2] = { name = "Mage scroll", classID = 0, subClassID = 4, unusable = true },
			[3] = { name = "Scroll", classID = 0, subClassID = 4, uncached = true },
		} })
		assert.is_true(Items.CanUse(1))
		assert.is_false(Items.CanUse(2))
		assert.is_false(Items.CanUse(3))
	end)
end)

describe("Items.OnCooldown", function()
	after_each(function() FakeWoW.Uninstall() end)

	local Items = Addon.Load({ "Items" }).Items
	local RUNNING = { [1] = { 253689.626, 3 } }

	it("is true only for an item whose cooldown runs", function()
		FakeWoW.Install({ cooldowns = RUNNING })
		assert.is_true(Items.OnCooldown(1))
		assert.is_false(Items.OnCooldown(2))
	end)

	it("is false, without an error, when the client does not say", function()
		FakeWoW.Install({ cooldowns = RUNNING, secretCooldowns = true })
		assert.is_false(Items.OnCooldown(1))
		C_Item.GetItemCooldown = function() error("blocked") end
		assert.is_false(Items.OnCooldown(1))
		C_Item.GetItemCooldown = nil
		assert.is_false(Items.OnCooldown(1))
	end)
end)
