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

	describe("FullColor", function()
		local NORMAL, FULL = { r = 1, g = 1, b = 1 }, { r = 0.5, g = 0.5, b = 0.5 }
		local Reveal = FakeWoW.Reveal

		it("never compares secret health (the fake raises an error if it does)", function()
			FakeWoW.Install({ health = { 100, 100 } })
			assert.is_false(pcall(function() return UnitHealth("player") >= 1 end))
			assert.equals(FULL, Reveal(Player.FullColor("health", NORMAL, FULL)))
			FakeWoW.Uninstall()
		end)

		it("gives a secret colour for health: it can only be passed on", function()
			FakeWoW.Install({ health = { 100, 100 } })
			local color = Player.FullColor("health", NORMAL, FULL)
			local r = color:GetRGB()
			assert.is_false(pcall(function() return r > 0.5 end))
			FakeWoW.Uninstall()
		end)

		it("is the full colour only at 100 % health", function()
			FakeWoW.Install({ health = { 99, 100 } })
			assert.equals(NORMAL, Reveal(Player.FullColor("health", NORMAL, FULL)))
			FakeWoW.Uninstall()
		end)

		it("reads readable mana directly", function()
			FakeWoW.Install({ mana = { 100, 100 } })
			assert.equals(FULL, Reveal(Player.FullColor("mana", NORMAL, FULL)))
			FakeWoW.Install({ mana = { 10, 100 } })
			assert.equals(NORMAL, Reveal(Player.FullColor("mana", NORMAL, FULL)))
			FakeWoW.Uninstall()
		end)

		it("lets the client decide for secret mana", function()
			FakeWoW.Install({ mana = { 100, 100 }, secretMana = true })
			assert.equals(FULL, Reveal(Player.FullColor("mana", NORMAL, FULL)))
			FakeWoW.Uninstall()
		end)

		it("needs readable full mana and full health for both", function()
			FakeWoW.Install({ health = { 100, 100 }, mana = { 100, 100 } })
			assert.equals(FULL, Reveal(Player.FullColor("both", NORMAL, FULL)))
			FakeWoW.Install({ health = { 100, 100 }, mana = { 10, 100 } })
			assert.equals(NORMAL, Reveal(Player.FullColor("both", NORMAL, FULL)))
			FakeWoW.Install({ health = { 100, 100 }, mana = { 100, 100 }, secretMana = true })
			assert.equals(NORMAL, Reveal(Player.FullColor("both", NORMAL, FULL)))
			FakeWoW.Uninstall()
		end)

		it("counts no mana bar as full mana", function()
			FakeWoW.Install({ health = { 100, 100 }, mana = { 0, 0 } })
			assert.equals(FULL, Reveal(Player.FullColor("both", NORMAL, FULL)))
			FakeWoW.Uninstall()
		end)

		it("falls back to the normal colour without colour curves", function()
			FakeWoW.Install({ health = { 100, 100 } })
			C_CurveUtil = nil
			assert.equals(NORMAL, Reveal(Player.FullColor("health", NORMAL, FULL)))
			FakeWoW.Uninstall()
		end)
	end)
end)
