local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")

-- The release zip leaves out the development tools (dev/, see scripts/package.sh). The addon must
-- start and answer its slash command without them.
describe("release without the development tools", function()
	local printed
	local realPrint = print

	before_each(function()
		printed = {}
		FakeUI.Install()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD }, bags = {} })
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
		QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil
		local files = {}
		for _, file in ipairs(Addon.LoadFiles()) do
			if not file:match("^dev/") then files[#files + 1] = file end
		end
		Addon.Load(files)
		print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
	end)

	after_each(function()
		print = realPrint
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil, nil, nil
		GetBindingKey, GetMacroIndexByName = nil, nil
	end)

	it("logs in, enters the world and answers /qfb selftest with the usual help", function()
		FakeUI.Fire("PLAYER_LOGIN")
		FakeUI.Fire("PLAYER_ENTERING_WORLD")
		SlashCmdList.QUICKFOODBAR("selftest")
		SlashCmdList.QUICKFOODBAR("harvest")
		assert.is_nil(QuickFoodBarSelfTest)
		local errors = 0
		for _, line in ipairs(printed) do
			if line:find("error", 1, true) then errors = errors + 1 end
		end
		assert.equals(0, errors)
		assert.equals(2, #printed)
	end)
end)
