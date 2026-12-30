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
		QuickFoodBarDB = nil
		ns = Addon.Load(Addon.LoadFiles())
	end)

	after_each(function()
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, QuickFoodBarDB = nil, nil, nil
	end)

	local function List() return ns.App.view end

	it("opens the list on key down and closes it on key up", function()
		QuickFoodBar_OnBinding("down")
		assert.is_true(List():IsShown())
		assert.equals("Bread", List().rows[1].Name:GetText())
		QuickFoodBar_OnBinding("up")
		assert.is_false(List():IsShown())
	end)

	it("with Key behaviour Press once, opens on one press and closes on the next", function()
		ns.Options.Init({ keyMode = "press" })
		QuickFoodBar_OnBinding("down")
		QuickFoodBar_OnBinding("up")
		assert.is_true(List():IsShown())
		QuickFoodBar_OnBinding("down")
		assert.is_false(List():IsShown())
	end)

	it("shows the bag food's tooltip text in a copyable box with /qfb export", function()
		C_TooltipInfo.GetItemByID = function(id)
			if id == 1 then return { lines = { { leftText = "Bread" }, { leftText = "Use: Restores 73 health over 18 sec.\194\160 Must remain seated." } } } end
			return { lines = {} }
		end
		C_Item.RequestLoadItemDataByID = function() end
		SlashCmdList.QUICKFOODBAR("export 42")
		local text = QuickFoodBarExport.Edit:GetText()
		assert.truthy(text:find("interface 16001", 1, true))
		assert.truthy(text:find("== 42 ==\n(loading", 1, true))
		assert.truthy(text:find("== 1 ==\nBread\nUse: Restores 73 health", 1, true))
		assert.truthy(text:find("bytes: Use: Restores 73 health over 18 sec.\\194\\160 Must", 1, true))
		assert.is_true(QuickFoodBarExport.Edit.highlighted)
	end)

	it("opens on /qfb toggle (the action bar macro), and closes on the next", function()
		ns.ActionBar.Anchor = function() return nil end
		SlashCmdList.QUICKFOODBAR("toggle")
		assert.is_true(List():IsShown())
		assert.is_true(List().press)
		SlashCmdList.QUICKFOODBAR("toggle")
		assert.is_false(List():IsShown())
	end)

	it("opens the addon's settings page with a bare /qfb", function()
		local opened = 0
		ns.SettingsPanel.Open = function() opened = opened + 1 end
		SlashCmdList.QUICKFOODBAR("")
		assert.equals(1, opened)
		assert.equals(0, #FakeUI.printed)
	end)

	it("shows the quick overview with /qfb help", function()
		SlashCmdList.QUICKFOODBAR("help")
		assert.is_true(QuickFoodBarHelp:IsOwnShown())
		assert.truthy(QuickFoodBarHelp.Text:GetText():find("1-9", 1, true))
	end)

	describe("first-use window", function()
		local key, macro

		before_each(function()
			key, macro = nil, 0
			QuickFoodBarWelcome = nil -- a window from an earlier test
			GetBindingKey = function() return key end
			GetMacroIndexByName = function() return macro end
			FakeUI.Fire("PLAYER_LOGIN")
		end)

		after_each(function() GetBindingKey, GetMacroIndexByName, SettingsPanel = nil, nil, nil end)

		local function Shown() return QuickFoodBarWelcome ~= nil and QuickFoodBarWelcome:IsOwnShown() end

		it("shows at login while there is no key and no macro", function()
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			assert.is_true(Shown())
		end)

		it("does not show when a key or the macro exists", function()
			key = "F"
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			assert.is_false(Shown())
		end)

		it("stays open once a key and the button are set, showing both, until Okay", function()
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			local before = QuickFoodBarWelcome.SetKey.Status:GetText()
			key = "F"
			FakeUI.Fire("UPDATE_BINDINGS")
			assert.is_true(Shown())
			assert.truthy(QuickFoodBarWelcome.SetKey.Status:GetText():find("F", 1, true))
			assert.is_false(before == QuickFoodBarWelcome.SetKey.Status:GetText())
			local noButton = QuickFoodBarWelcome.ActionBar.Status:GetText()
			macro = 1
			FakeUI.Fire("UPDATE_MACROS")
			assert.is_true(Shown())
			assert.is_false(noButton == QuickFoodBarWelcome.ActionBar.Status:GetText())
			FakeUI.Run(QuickFoodBarWelcome.Okay, "OnClick")
			assert.is_false(Shown())
			assert.is_false(QuickFoodBarDB.welcomeDismissed)
		end)

		it("picks each style and previews the list in it, until the window closes", function()
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			local preview = QuickFoodBarWelcomePreviewList
			assert.is_true(preview:IsOwnShown())
			for _, b in ipairs(QuickFoodBarWelcome.Styles) do
				FakeUI.Run(b, "OnClick")
				assert.equals(b.value, QuickFoodBarDB.style)
				assert.is_true(b.highlightLocked)
				assert.is_true(preview:IsOwnShown())
				for _, other in ipairs(QuickFoodBarWelcome.Styles) do
					if other ~= b then assert.is_false(other.highlightLocked) end
				end
			end
			FakeUI.Run(QuickFoodBarWelcome.Okay, "OnClick")
			assert.is_false(preview:IsOwnShown())
		end)

		it("stays open while Set key opens the Settings page, and Escape there closes only the page", function()
			-- The client's Settings page: opening it, and Escape on it, close every UISpecialFrames window.
			local function CloseSpecialWindows()
				for _, name in ipairs(UISpecialFrames) do _G[name]:Hide() end
			end
			local page = CreateFrame("Frame", "SettingsPanel", UIParent)
			page:Hide()
			Settings.OpenToCategory = function()
				CloseSpecialWindows()
				page:Show()
			end
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			FakeUI.Run(QuickFoodBarWelcome.SetKey, "OnClick")
			assert.is_true(Shown())
			CloseSpecialWindows() -- Escape on the page
			page:Hide()
			assert.is_true(Shown())
			CloseSpecialWindows() -- Escape again, with the page closed
			assert.is_false(Shown())
		end)

		it("hides the preview when combat starts", function()
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			FakeUI.Fire("PLAYER_REGEN_DISABLED")
			assert.is_false(QuickFoodBarWelcomePreviewList:IsOwnShown())
		end)

		it("stays away for good when closed with Don't show this again ticked", function()
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			QuickFoodBarWelcome.DontShow:SetChecked(true)
			QuickFoodBarWelcome:Hide()
			assert.is_true(QuickFoodBarDB.welcomeDismissed)
		end)

		it("does not show after Don't show this again", function()
			QuickFoodBarDB.welcomeDismissed = true
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			assert.is_false(Shown())
		end)
	end)

	describe("the buff items setting", function()
		local setting

		before_each(function()
			QuickFoodBarWelcome = nil
			GetBindingKey = function() return nil end
			GetMacroIndexByName = function() return 0 end
			-- The Settings page shows and changes a setting through the table and key it was registered with.
			Settings.RegisterAddOnSetting = function(_, _, key, tbl)
				if key == "buffItems" then setting = { tbl = tbl, key = key } end
				return {}
			end
			FakeUI.Fire("PLAYER_LOGIN")
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
		end)

		after_each(function() GetBindingKey, GetMacroIndexByName = nil, nil end)

		local function Tick(box)
			box:SetChecked(not box:GetChecked())
			FakeUI.Run(box, "OnClick")
		end

		it("has a checkbox in the first-use window that starts at the option's default", function()
			local box = QuickFoodBarWelcome.BuffItems
			assert.equals(ns.Options.DEFAULTS.buffItems, box:GetChecked())
			assert.equals(ns.SettingsPanel.BUFF_ITEMS.label, box.Label:GetText())
		end)

		it("changes the one option from the first-use window, where the Settings page reads it", function()
			local box = QuickFoodBarWelcome.BuffItems
			Tick(box)
			assert.equals(not ns.Options.DEFAULTS.buffItems, ns.Options.Get("buffItems"))
			assert.equals(ns.Options.Get("buffItems"), setting.tbl[setting.key])
			Tick(box)
			assert.equals(ns.Options.DEFAULTS.buffItems, setting.tbl[setting.key])
		end)

		it("shows in the first-use window what the Settings page set", function()
			setting.tbl[setting.key] = not ns.Options.DEFAULTS.buffItems
			QuickFoodBarWelcome:Hide()
			FakeUI.Fire("PLAYER_ENTERING_WORLD")
			ns.WelcomeBox.Show(QuickFoodBarWelcome.actions)
			assert.equals(not ns.Options.DEFAULTS.buffItems, QuickFoodBarWelcome.BuffItems:GetChecked())
		end)

		it("shows the Buffs tab in the first-use preview while the box is ticked, and only then", function()
			local box, preview = QuickFoodBarWelcome.BuffItems, ns.WelcomeBox.preview
			local function HasBuffsTab()
				for _, tab in ipairs(ns.Groups.Tabs(preview.entries)) do
					if tab == ns.Groups.BUFFS then return true end
				end
				return false
			end
			assert.equals(box:GetChecked(), HasBuffsTab())
			Tick(box)
			assert.equals(box:GetChecked(), HasBuffsTab())
			Tick(box)
			assert.equals(box:GetChecked(), HasBuffsTab())
			assert.is_true(#ns.Groups.Filter(preview.entries, "all") > 0)
		end)
	end)

	it("creates the saved options on login", function()
		FakeUI.Fire("PLAYER_LOGIN")
		assert.same(ns.Options.DEFAULTS, QuickFoodBarDB)
	end)

	it("says once per combat in chat why the list does not open", function()
		InCombatLockdown = function() return true end
		ns.ActionBar.Anchor = function() return nil end
		QuickFoodBar_OnBinding("down")
		QuickFoodBar_OnBinding("up")
		QuickFoodBar_OnBinding("down")
		SlashCmdList.QUICKFOODBAR("toggle")
		assert.is_false(List():IsShown())
		assert.equals(1, #FakeUI.printed)
		assert.truthy(FakeUI.printed[1]:find("combat", 1, true))
		FakeUI.Fire("PLAYER_REGEN_ENABLED") -- the next combat says it again, once
		QuickFoodBar_OnBinding("down")
		QuickFoodBar_OnBinding("down")
		assert.equals(2, #FakeUI.printed)
	end)

	it("closes the list at once when combat starts", function()
		QuickFoodBar_OnBinding("down")
		FakeUI.Fire("PLAYER_REGEN_DISABLED")
		assert.is_false(List().frame:IsOwnShown())
	end)

	it("refreshes an open list when the bags change", function()
		QuickFoodBar_OnBinding("down")
		FakeWoW.Install({ items = { [2] = FakeWoW.WATER }, bags = { [0] = { size = 16, [1] = { itemID = 2, count = 1 } } } })
		FakeUI.Fire("BAG_UPDATE_DELAYED")
		assert.equals("Water", List().rows[1].Name:GetText())
	end)

	it("reports an error in chat once, and passes it to the error handler", function()
		ns.App.OnBinding = function() error("boom", 0) end
		QuickFoodBar_OnBinding("down")
		QuickFoodBar_OnBinding("down")
		assert.equals(1, #FakeUI.printed)
		assert.truthy(FakeUI.printed[1]:find("boom", 1, true))
		assert.same({ "boom" }, FakeUI.errors)
	end)

	it("closes the list after a row is clicked", function()
		QuickFoodBar_OnBinding("down")
		FakeUI.Run(List().rows[1], "PostClick")
		assert.is_false(List():IsShown())
	end)

	it("closes the list and opens the settings from the gear", function()
		local opened = 0
		ns.SettingsPanel.Open = function() opened = opened + 1 end
		QuickFoodBar_OnBinding("down")
		FakeUI.Run(List().gear, "OnClick")
		assert.equals(1, opened)
		assert.is_false(List():IsShown())
	end)

	describe("with the list set to stay open after a use", function()
		before_each(function() ns.Options.Init({ afterUse = "open" }) end)

		it("leaves the list open after a row click while the key is held, and closes it on key up", function()
			QuickFoodBar_OnBinding("down")
			FakeUI.Click(List().rows[1])
			assert.equals(1, #FakeUI.uses)
			assert.is_true(List():IsShown())
			QuickFoodBar_OnBinding("up")
			assert.is_false(List():IsShown())
		end)

		it("opened from the action bar button, stays open after a row click until the next toggle", function()
			ns.ActionBar.Anchor = function() return nil end
			SlashCmdList.QUICKFOODBAR("toggle")
			FakeUI.Click(List().rows[1])
			assert.is_true(List():IsShown())
			SlashCmdList.QUICKFOODBAR("toggle")
			assert.is_false(List():IsShown())
		end)

		it("still closes from the gear", function()
			ns.SettingsPanel.Open = function() end
			QuickFoodBar_OnBinding("down")
			FakeUI.Click(List().rows[1])
			FakeUI.Run(List().gear, "OnClick")
			assert.is_false(List():IsShown())
		end)
	end)
end)
