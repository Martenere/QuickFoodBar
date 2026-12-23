local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")

-- "/qfb harvest" through the whole addon, with a fake client whose item data covers a few IDs.
describe("harvest", function()
	local ns, popup, requested, items

	local function Start()
		FakeUI.Install()
		FakeWoW.Install({ items = items, bags = {} })
		-- The client's item data: unknown IDs give nothing.
		local instant = C_Item.GetItemInfoInstant
		C_Item.GetItemInfoInstant = function(id) if items[id] then return instant(id) end end
		local request = C_Item.RequestLoadItemDataByID
		C_Item.RequestLoadItemDataByID = function(id) requested[id] = true; request(id) end
		C_Item.GetItemSpell = function(id) if items[id] and items[id].spellID then return "", items[id].spellID end end
		C_Spell = { RequestLoadSpellData = function() end, GetSpellDescription = function(id) return "spell " .. id end }
		GetLocale = function() return "enUS" end
		Settings = {
			VarType = { Boolean = "Boolean" },
			RegisterVerticalLayoutCategory = function() return {}, { AddInitializer = function() end } end,
			RegisterAddOnSetting = function() return {} end,
			CreateCheckbox = function() end,
			RegisterAddOnCategory = function() end,
		}
		CreateSettingsButtonInitializer = function() return {} end
		GetBindingKey = function() return "F" end
		GetMacroIndexByName = function() return 0 end
		ns = Addon.Load(Addon.LoadFiles())
		ns.Harvest.MAX_ID = 20
		FakeUI.Fire("PLAYER_LOGIN")
	end

	before_each(function()
		popup, requested = nil, {}
		items = {
			[1] = FakeWoW.BREAD,
			[2] = FakeWoW.WATER,
			[3] = FakeWoW.POTION, -- not food or drink
			[4] = { name = "Stale Bread", classID = 0, subClassID = 5, effect = "Restores 1 health.", effectLoading = true,
				spellID = 99 },
		}
		ReloadUI = function() end
		StaticPopupDialogs = {}
		StaticPopup_Show = function(which, text) popup = { which = which, text = text } end
		time, date = os.time, os.date
		QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil
		Start()
	end)

	after_each(function()
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil, nil, nil
		ReloadUI, StaticPopupDialogs, StaticPopup_Show, time, date = nil, nil, nil, nil, nil
		GetBindingKey, GetMacroIndexByName, GetLocale, C_Spell = nil, nil, nil, nil
	end)

	local function Harvested() return QuickFoodBarSelfTest.harvest.enUS end

	it("saves the Use text of every food and drink item, and only those, then asks for the reload that writes it", function()
		SlashCmdList.QUICKFOODBAR("harvest")
		local harvest = Harvested()
		assert.is_true(harvest.done)
		assert.truthy(harvest.items[1].use:find(FakeWoW.BREAD.effect, 1, true))
		assert.truthy(harvest.items[2].use:find(FakeWoW.WATER.effect, 1, true))
		assert.is_nil(harvest.items[3])
		assert.truthy(popup)
	end)

	it("saves each item's Use spell, the key of the effect table", function()
		items[5] = { name = "Cake", classID = 0, subClassID = 5, effect = "Restores 9 health.", spellID = 98 }
		SlashCmdList.QUICKFOODBAR("harvest")
		assert.equals(98, Harvested().items[5].spellID)
	end)

	it("keeps an item whose Use line never loads as missing, with its spell text", function()
		SlashCmdList.QUICKFOODBAR("harvest")
		assert.is_true(Harvested().missing[4])
		assert.equals("spell 99", Harvested().items[4].spell)
		assert.is_nil(Harvested().missing[1])
	end)

	it("waits for an item the client has not loaded yet instead of saving the placeholder", function()
		items[5] = { name = "Moist Cake", classID = 0, subClassID = 5, effect = "Restores 9 health.", spellID = 98 }
		local asked, getItem, getSpell = 0, C_TooltipInfo.GetItemByID, C_Item.GetItemSpell
		C_TooltipInfo.GetItemByID = function(id)
			if id ~= 5 then return getItem(id) end
			asked = asked + 1
			if asked < 3 then return { lines = { { leftText = "Retrieving item information" } } } end
			return getItem(id)
		end
		C_Item.GetItemSpell = function(id)
			if id == 5 and asked < 3 then return nil end
			return getSpell(id)
		end
		SlashCmdList.QUICKFOODBAR("harvest")
		assert.equals("Moist Cake", Harvested().items[5].name)
		assert.truthy(Harvested().items[5].use:find("Restores 9 health.", 1, true))
		assert.is_nil(Harvested().missing[5])
	end)

	it("tries the missing items again when it goes on", function()
		QuickFoodBarSelfTest = { harvest = { enUS = { client = "x", items = { [1] = { name = "Bread" } }, missing = { [1] = true } } } }
		Start()
		requested = {}
		SlashCmdList.QUICKFOODBAR("harvest")
		assert.is_true(requested[1])
		assert.is_nil(Harvested().missing[1])
	end)

	it("goes on after a reload without asking for the items it has", function()
		QuickFoodBarSelfTest = { harvest = { enUS = { client = "x", items = { [1] = { name = "Bread", use = "kept" } }, missing = {} } } }
		Start()
		requested = {}
		SlashCmdList.QUICKFOODBAR("harvest")
		assert.is_nil(requested[1])
		assert.equals("kept", Harvested().items[1].use)
		assert.truthy(Harvested().items[2])
	end)

	it("marks when it started and is not done again until every item is in", function()
		QuickFoodBarSelfTest = { harvest = { enUS = { client = "x", items = {}, missing = {}, done = true, started = 1 } } }
		Start()
		local after = C_Timer.After
		C_Timer.After = function() end -- stop after the first slice
		SlashCmdList.QUICKFOODBAR("harvest")
		C_Timer.After = after
		assert.is_nil(Harvested().done)
		assert.is_true(Harvested().started > 1)
	end)

	it("starts over with restart", function()
		QuickFoodBarSelfTest = { harvest = { enUS = { client = "x", items = { [1] = { name = "Bread", use = "kept" } }, missing = {} } } }
		Start()
		SlashCmdList.QUICKFOODBAR("harvest restart")
		assert.is_false(Harvested().items[1].use == "kept")
	end)
end)
