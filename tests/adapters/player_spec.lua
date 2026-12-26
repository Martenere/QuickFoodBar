local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

describe("Player", function()
	after_each(function() FakeWoW.Uninstall() end)

	local Player = Addon.Load({ "Player" }).Player

	it("returns the player level", function()
		FakeWoW.Install({ level = 23 })
		assert.equals(23, Player.Level())
	end)

	it("reports combat lockdown", function()
		FakeWoW.Install({ combat = true })
		assert.is_true(Player.InCombat())
		FakeWoW.Install({})
		assert.is_false(Player.InCombat())
	end)

	describe("FullColor", function()
		local NORMAL, FULL = { r = 1, g = 1, b = 1 }, { r = 0.5, g = 0.5, b = 0.5 }
		local Reveal = FakeWoW.Reveal

		it("never compares secret health (the fake raises an error if it does)", function()
			FakeWoW.Install({ health = { 100, 100 } })
			assert.is_false(pcall(function() return UnitHealth("player") >= 1 end))
			assert.equals(FULL, Reveal(Player.FullColor("health", NORMAL, FULL)))
		end)

		it("gives a secret colour for health: it can only be passed on", function()
			FakeWoW.Install({ health = { 100, 100 } })
			local color = Player.FullColor("health", NORMAL, FULL)
			local r = color:GetRGB()
			assert.is_false(pcall(function() return r > 0.5 end))
		end)

		it("is the full colour only at 100 % health", function()
			FakeWoW.Install({ health = { 99, 100 } })
			assert.equals(NORMAL, Reveal(Player.FullColor("health", NORMAL, FULL)))
		end)

		it("reads readable mana directly", function()
			FakeWoW.Install({ mana = { 100, 100 } })
			assert.equals(FULL, Reveal(Player.FullColor("mana", NORMAL, FULL)))
			FakeWoW.Install({ mana = { 10, 100 } })
			assert.equals(NORMAL, Reveal(Player.FullColor("mana", NORMAL, FULL)))
		end)

		it("lets the client decide for secret mana", function()
			FakeWoW.Install({ mana = { 100, 100 }, secretMana = true })
			assert.equals(FULL, Reveal(Player.FullColor("mana", NORMAL, FULL)))
		end)

		it("needs readable full mana and full health for both", function()
			FakeWoW.Install({ health = { 100, 100 }, mana = { 100, 100 } })
			assert.equals(FULL, Reveal(Player.FullColor("both", NORMAL, FULL)))
			FakeWoW.Install({ health = { 100, 100 }, mana = { 10, 100 } })
			assert.equals(NORMAL, Reveal(Player.FullColor("both", NORMAL, FULL)))
			FakeWoW.Install({ health = { 100, 100 }, mana = { 100, 100 }, secretMana = true })
			assert.equals(NORMAL, Reveal(Player.FullColor("both", NORMAL, FULL)))
		end)

		it("counts no mana bar as full mana", function()
			FakeWoW.Install({ health = { 100, 100 }, mana = { 0, 0 } })
			assert.equals(FULL, Reveal(Player.FullColor("both", NORMAL, FULL)))
		end)

		it("falls back to the normal colour without colour curves", function()
			FakeWoW.Install({ health = { 100, 100 } })
			C_CurveUtil = nil
			assert.equals(NORMAL, Reveal(Player.FullColor("health", NORMAL, FULL)))
		end)
	end)
end)

describe("Player.Weapons", function()
	after_each(function() FakeWoW.Uninstall() end)

	local Player = Addon.Load({ "Player" }).Player
	local items = { [1] = FakeWoW.MACE, [2] = FakeWoW.DAGGER, [3] = FakeWoW.SHIELD }

	it("gives the main hand and off hand weapons with their slot, name, icon and quality", function()
		FakeWoW.Install({ items = items, equipped = { [16] = 1, [17] = 2 } })
		local weapons = Player.Weapons()
		assert.equals(2, #weapons)
		assert.equals(16, weapons[1].slot)
		for _, field in ipairs({ "name", "icon", "quality" }) do assert.equals(FakeWoW.MACE[field], weapons[1][field], field) end
		assert.equals(17, weapons[2].slot)
		assert.equals(FakeWoW.DAGGER.name, weapons[2].name)
	end)

	it("leaves out an off hand that is a shield, and empty hands", function()
		FakeWoW.Install({ items = items, equipped = { [16] = 1, [17] = 3 } })
		assert.equals(1, #Player.Weapons())
		assert.equals(16, Player.Weapons()[1].slot)
		FakeWoW.Install({ items = items, equipped = {} })
		assert.same({}, Player.Weapons())
	end)
end)
