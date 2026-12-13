local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")

-- The whole addon, as the client loads it from Load.xml, with fake WoW and UI APIs.
describe("Main wiring", function()
	local ns

	before_each(function()
		FakeUI.Install()
		FakeWoW.Install({
			items = { [1] = FakeWoW.BREAD },
			bags = { [0] = { size = 16, [1] = { itemID = 1, count = 3 } } },
		})
		Settings = {
			VarType = { Boolean = "Boolean" },
			RegisterVerticalLayoutCategory = function() return {}, { AddInitializer = function() end } end,
			RegisterAddOnSetting = function() return {} end,
			CreateCheckbox = function() end,
			RegisterAddOnCategory = function() end,
		}
		CreateSettingsButtonInitializer = function() return {} end
		ConsumableWheelDB = nil
		ns = Addon.Load(Addon.LoadFiles())
	end)

	after_each(function()
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, ConsumableWheelDB = nil, nil, nil
	end)

	local function List() return ns.App.view end

	it("opens the list on key down and closes it on key up", function()
		ConsumableWheel_OnBinding("down")
		assert.is_true(List():IsShown())
		assert.equals("Bread", List().rows[1].Name:GetText())
		ConsumableWheel_OnBinding("up")
		assert.is_false(List():IsShown())
	end)

	it("with Key behaviour Press once, opens on one press and closes on the next", function()
		ns.Options.Init({ keyMode = "press" })
		ConsumableWheel_OnBinding("down")
		ConsumableWheel_OnBinding("up")
		assert.is_true(List():IsShown())
		ConsumableWheel_OnBinding("down")
		assert.is_false(List():IsShown())
	end)

	it("shows the bag food's tooltip text in a copyable box with /cw export", function()
		C_TooltipInfo.GetItemByID = function(id)
			if id == 1 then return { lines = { { leftText = "Bread" }, { leftText = "Use: Restores 73 health over 18 sec.\194\160 Must remain seated." } } } end
			return { lines = {} }
		end
		C_Item.RequestLoadItemDataByID = function() end
		SlashCmdList.CONSUMABLEWHEEL("export 42")
		local text = ConsumableWheelExport.Edit:GetText()
		assert.truthy(text:find("interface 16001", 1, true))
		assert.truthy(text:find("== 42 ==\n(loading", 1, true))
		assert.truthy(text:find("== 1 ==\nBread\nUse: Restores 73 health", 1, true))
		assert.truthy(text:find("bytes: Use: Restores 73 health over 18 sec.\\194\\160 Must", 1, true))
		assert.is_true(ConsumableWheelExport.Edit.highlighted)
	end)

	it("opens on /cw toggle (the action bar macro), and closes on the next", function()
		ns.ActionBar.Anchor = function() return nil end
		SlashCmdList.CONSUMABLEWHEEL("toggle")
		assert.is_true(List():IsShown())
		assert.is_true(List().press)
		SlashCmdList.CONSUMABLEWHEEL("toggle")
		assert.is_false(List():IsShown())
	end)

	it("shows the quick overview with /cw help", function()
		SlashCmdList.CONSUMABLEWHEEL("help")
		assert.is_true(ConsumableWheelHelp:IsOwnShown())
		assert.truthy(ConsumableWheelHelp.Text:GetText():find("1-9", 1, true))
	end)

	describe("first-use window", function()
		local key, macro

		before_each(function()
			key, macro = nil, 0
			ConsumableWheelWelcome = nil -- a window from an earlier test
			GetBindingKey = function() return key end
			GetMacroIndexByName = function() return macro end
			FakeUI.Fire("PLAYER_LOGIN")
		end)

		after_each(function() GetBindingKey, GetMacroIndexByName = nil, nil end)

		local function Shown() return ConsumableWheelWelcome ~= nil and ConsumableWheelWelcome:IsOwnShown() end

		it("shows at login while there is no key and no macro", function()
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			assert.is_true(Shown())
		end)

		it("does not show when a key or the macro exists", function()
			key = "F"
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			assert.is_false(Shown())
		end)

		it("closes itself once a key is set", function()
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			key = "F"
			FakeUI.Fire("UPDATE_BINDINGS")
			assert.is_false(Shown())
		end)

		it("stays away for good when closed with Don't show this again ticked", function()
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			ConsumableWheelWelcome.DontShow:SetChecked(true)
			ConsumableWheelWelcome:Hide()
			assert.is_true(ConsumableWheelDB.welcomeDismissed)
		end)

		it("does not show after Don't show this again", function()
			ConsumableWheelDB.welcomeDismissed = true
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			assert.is_false(Shown())
		end)

		it("shows once after the debug reset, even with a key, and undoes Don't show this again", function()
			key = "F"
			ConsumableWheelDB.welcomeDismissed, ConsumableWheelDB.welcomeForce = false, true
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			assert.is_true(Shown())
			FakeUI.Fire("UPDATE_BINDINGS")
			assert.is_true(Shown()) -- forced: stays until closed
			assert.is_false(ConsumableWheelDB.welcomeForce)
		end)
	end)

	it("creates the saved options on login", function()
		FakeUI.Fire("PLAYER_LOGIN")
		assert.same(ns.Options.DEFAULTS, ConsumableWheelDB)
	end)

	it("closes the list at once when combat starts", function()
		ConsumableWheel_OnBinding("down")
		FakeUI.Fire("PLAYER_REGEN_DISABLED")
		assert.is_false(List().frame:IsOwnShown())
	end)

	it("refreshes an open list when the bags change", function()
		ConsumableWheel_OnBinding("down")
		FakeWoW.Install({ items = { [2] = FakeWoW.WATER }, bags = { [0] = { size = 16, [1] = { itemID = 2, count = 1 } } } })
		FakeUI.Fire("BAG_UPDATE_DELAYED")
		assert.equals("Water", List().rows[1].Name:GetText())
	end)

	it("reports an error in chat once, and passes it to the error handler", function()
		ns.App.OnBinding = function() error("boom", 0) end
		ConsumableWheel_OnBinding("down")
		ConsumableWheel_OnBinding("down")
		assert.equals(1, #FakeUI.printed)
		assert.truthy(FakeUI.printed[1]:find("boom", 1, true))
		assert.same({ "boom" }, FakeUI.errors)
	end)

	it("closes the list after a row is clicked", function()
		ConsumableWheel_OnBinding("down")
		FakeUI.Run(List().rows[1], "PostClick")
		assert.is_false(List():IsShown())
	end)

	it("closes the list and opens the settings from the gear", function()
		local opened = 0
		ns.SettingsPanel.Open = function() opened = opened + 1 end
		ConsumableWheel_OnBinding("down")
		FakeUI.Run(List().gear, "OnClick")
		assert.equals(1, opened)
		assert.is_false(List():IsShown())
	end)
end)
