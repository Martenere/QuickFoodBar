local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

describe("Player", function()
	local Player = Addon.Load({ "adapters/Player.lua" }).Player

	it("returns the player level", function()
		FakeWoW.Install({ level = 23 })
		assert.equals(23, Player.Level())
		FakeWoW.Uninstall()
	end)

	it("reports combat lockdown", function()
		FakeWoW.Install({ combat = true })
		assert.is_true(Player.InCombat())
		FakeWoW.Install({})
		assert.is_false(Player.InCombat())
		FakeWoW.Uninstall()
	end)
end)
