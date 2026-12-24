local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")

-- The development window through the whole addon: /qfb dev or its key binding opens it, a click or a
-- number key runs a command.
describe("development commands window", function()
	local ns, reloads

	before_each(function()
		FakeUI.Install()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD }, bags = { [0] = { size = 16 } } })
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
		reloads = 0
		ReloadUI = function() reloads = reloads + 1 end
		QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil
		ns = Addon.Load(Addon.LoadFiles())
		FakeUI.Fire("PLAYER_LOGIN")
	end)

	after_each(function()
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil, nil, nil
		ReloadUI, GetBindingKey, GetMacroIndexByName = nil, nil, nil
	end)

	local function Index(macro)
		for i, entry in ipairs(ns.DevMenu.COMMANDS) do
			if entry.macro == macro then return i end
		end
	end

	-- The client's secure macro button: a click runs its line as if typed, then PostClick.
	local function Click(button)
		assert.equals("macro", button:GetAttribute("type"))
		local line = button:GetAttribute("macrotext")
		if line == "/reload" then ReloadUI() else SlashCmdList.QUICKFOODBAR(assert(line:match("^/qfb (.*)$"))) end
		FakeUI.Run(button, "PostClick")
	end

	it("opens with /qfb dev and with its key binding, and closes on the next", function()
		SlashCmdList.QUICKFOODBAR("dev")
		assert.is_true(ns.DevMenu.frame:IsShown())
		QuickFoodBar_OnDevBinding()
		assert.is_false(ns.DevMenu.frame:IsShown())
		QuickFoodBar_OnDevBinding()
		assert.is_true(ns.DevMenu.frame:IsShown())
	end)

	it("runs a command as typed on a click, and closes", function()
		SlashCmdList.QUICKFOODBAR("dev")
		Click(ns.DevMenu.frame.buttons[Index("/qfb selftest")])
		assert.equals(1, reloads)
		assert.is_true(QuickFoodBarSelfTest.pending ~= nil)
		assert.is_false(ns.DevMenu.frame:IsShown())
		SlashCmdList.QUICKFOODBAR("dev")
		Click(ns.DevMenu.frame.buttons[Index("/reload")])
		assert.equals(2, reloads)
	end)

	it("does not open in combat", function()
		InCombatLockdown = function() return true end
		SlashCmdList.QUICKFOODBAR("dev")
		assert.is_true(ns.DevMenu.frame == nil or not ns.DevMenu.frame:IsShown())
	end)

	it("binds the number keys to the commands only while open", function()
		SlashCmdList.QUICKFOODBAR("dev")
		local i = Index("/qfb selftest suites")
		assert.equals(ns.DevMenu.frame.buttons[i]:GetName(), FakeUI.bindings[tostring(i)])
		QuickFoodBar_OnDevBinding()
		assert.is_nil(FakeUI.bindings[tostring(i)])
	end)

	it("closes, and frees the number keys, when combat starts", function()
		SlashCmdList.QUICKFOODBAR("dev")
		FakeUI.Fire("PLAYER_REGEN_DISABLED")
		assert.is_false(ns.DevMenu.frame:IsShown())
		assert.same({}, FakeUI.bindings)
	end)
end)
