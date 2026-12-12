local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

describe("Player.Level", function()
	local Player = Addon.Load({ "adapters/Player.lua" }).Player

	it("returns the player level", function()
		FakeWoW.Install({ level = 23 })
		assert.equals(23, Player.Level())
		FakeWoW.Uninstall()
	end)
end)
