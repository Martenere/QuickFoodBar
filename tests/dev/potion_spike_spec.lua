local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")

-- The potion key spike through the whole addon: the hidden buttons hold the bags' strongest potions,
-- written out of combat only.
describe("potion key spike", function()
	local ns, world, macros, edited

	local function Potion(name, effect, minLevel)
		return { name = name, icon = 1, classID = 0, subClassID = 1, itemLevel = 10, minLevel = minLevel or 1, effect = effect }
	end

	before_each(function()
		FakeUI.Install()
		world = {
			level = 30,
			items = {
				[1] = FakeWoW.BREAD,
				[118] = Potion("Minor Healing Potion", "Restores 70 to 90 health. (2 Min Cooldown)"),
				[929] = Potion("Healing Potion", "Restores 280 to 360 health. (2 Min Cooldown)"),
				[13446] = Potion("Major Healing Potion", "Restores 1050 to 1750 health. (2 Min Cooldown)", 45),
				[2455] = Potion("Minor Mana Potion", "Restores 140 to 180 mana. (2 Min Cooldown)"),
				[2459] = Potion("Swiftness Potion", "Increases run speed by 50% for 15 sec. (2 Min Cooldown)"),
			},
			bags = { [0] = { size = 16, [1] = { itemID = 1, count = 5 }, [2] = { itemID = 118, count = 3 },
				[3] = { itemID = 929, count = 2 }, [4] = { itemID = 13446, count = 1 }, [5] = { itemID = 2455, count = 4 },
				[6] = { itemID = 2459, count = 1 } } },
		}
		FakeWoW.Install(world)
		Settings = {
			VarType = { Boolean = "Boolean" },
			RegisterVerticalLayoutCategory = function() return {}, { AddInitializer = function() end } end,
			RegisterAddOnSetting = function() return {} end,
			CreateCheckbox = function() end,
			RegisterAddOnCategory = function() end,
		}
		CreateSettingsButtonInitializer = function() return {} end
		macros, edited = {}, {}
		GetMacroIndexByName = function(name) return macros[name] or 0 end
		CreateMacro = function(name, _, body) macros[name] = 7; edited[7] = body; return 7 end
		EditMacro = function(index, _, _, body) edited[index] = body end
		PickupMacro = function() end
		QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil
		ns = Addon.Load(Addon.LoadFiles())
		FakeUI.Fire("PLAYER_LOGIN")
		FakeUI.Fire("PLAYER_ENTERING_WORLD")
	end)

	after_each(function()
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil, nil, nil
		GetMacroIndexByName, CreateMacro, EditMacro, PickupMacro = nil, nil, nil, nil
		for _, name in pairs(ns.PotionSpike.BUTTONS) do _G[name] = nil end
	end)

	local function Uses(kind)
		local ids = {}
		for id in _G[ns.PotionSpike.BUTTONS[kind]]:GetAttribute("macrotext"):gmatch("item:(%d+)") do ids[#ids + 1] = tonumber(id) end
		return ids
	end

	it("fills a secure macro button per kind with the potions the player can use, strongest first", function()
		for _, kind in ipairs(ns.Potions.KINDS) do
			assert.equals("macro", _G[ns.PotionSpike.BUTTONS[kind]]:GetAttribute("type"))
		end
		assert.same({ 929, 118 }, Uses("heal"))
		assert.same({ 2455 }, Uses("mana"))
	end)

	it("takes up what the bags hold when combat starts", function()
		world.bags[0][3] = nil
		FakeUI.Fire("PLAYER_REGEN_DISABLED")
		assert.same({ 118 }, Uses("heal"))
	end)

	it("writes nothing in combat, and catches up when combat ends", function()
		world.combat = true
		world.bags[0][3] = nil
		ns.PotionSpike.Rebuild("test")
		assert.same({ 929, 118 }, Uses("heal"))
		world.combat = false
		FakeUI.Fire("PLAYER_REGEN_ENABLED")
		assert.same({ 118 }, Uses("heal"))
	end)

	it("makes a macro with the same potions, and keeps it up to date", function()
		SlashCmdList.QUICKFOODBAR("potion heal")
		local index = macros[ns.PotionSpike.MACROS.heal]
		assert.truthy(edited[index]:find("item:929", 1, true))
		world.bags[0][3] = nil
		FakeUI.Fire("PLAYER_REGEN_DISABLED")
		assert.is_nil(edited[index]:find("item:929", 1, true))
		assert.truthy(edited[index]:find("item:118", 1, true))
	end)

	it("with the decoy on, starts each kind with an item the player does not have", function()
		SlashCmdList.QUICKFOODBAR("potion decoy")
		local uses = Uses("heal")
		assert.is_nil(world.items[uses[1]])
		assert.same({ 929, 118 }, { uses[2], uses[3] })
		SlashCmdList.QUICKFOODBAR("potion decoy")
		assert.same({ 929, 118 }, Uses("heal"))
	end)

	it("logs a click with the lines it ran, for the self-test report", function()
		FakeUI.Run(_G[ns.PotionSpike.BUTTONS.heal], "PostClick", "LeftButton", true)
		local click
		for _, entry in ipairs(QuickFoodBarSelfTest.potions.log) do
			if entry.event == "click" then click = entry end
		end
		assert.equals("heal", click.kind)
		assert.truthy(click.text:find("item:929", 1, true))
	end)
end)
