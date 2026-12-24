local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")

-- "/qfb selftest suites" through the whole addon, with a fake client that can reload and turn addons
-- on or off per character: a change counts once saved, and an addon loads at a reload when it is on.
describe("self-test in each UI suite", function()
	local ns, reloads, popup, enabled, state, loaded, suites, known, characterFirst

	local function Start()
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
		loaded, state = {}, {}
		for name, on in pairs(enabled) do loaded[name], state[name] = on, on end
		ns = Addon.Load(Addon.LoadFiles())
		ns.Suites.LIST = suites
		FakeUI.Fire("PLAYER_LOGIN")
		FakeUI.Fire("PLAYER_ENTERING_WORLD")
	end

	before_each(function()
		reloads, popup = 0, nil
		suites = { "SuiteA", "SuiteB", "NotInstalled" }
		enabled = { SuiteA = true, SuiteB = false, Other = true }
		StaticPopupDialogs = {}
		StaticPopup_Show = function(which, text) popup = { which = which, text = text } end
		ReloadUI = function() reloads = reloads + 1 end
		Screenshot = function() end
		UnitName = function() return "Tester" end
		UnitGUID = function() return "Player-1-00000001" end
		-- As the real client: a character argument it does not know reads every addon as on (2) and
		-- changes nothing.
		known, characterFirst = "Player-1-00000001", false
		local function Args(a, b) if characterFirst then return b, a end return a, b end
		C_AddOns = {
			GetAddOnInfo = function(name)
				if enabled[name] == nil then return nil, nil, nil, false, "MISSING" end
				return name, name, "", true
			end,
			GetAddOnEnableState = function(...)
				local name, character = Args(...)
				if character ~= known then return 2 end
				return state[name] and 2 or 0
			end,
			EnableAddOn = function(...) local name, character = Args(...); if character == known then state[name] = true end end,
			DisableAddOn = function(...) local name, character = Args(...); if character == known then state[name] = false end end,
			SaveAddOns = function() for name, on in pairs(state) do enabled[name] = on end end,
			IsAddOnLoaded = function(name) return loaded[name] or false end,
		}
		time, date = os.time, os.date
		QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil
		Start()
	end)

	after_each(function()
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil, nil, nil
		ReloadUI, Screenshot, time, date, UnitName, UnitGUID, C_AddOns = nil, nil, nil, nil, nil, nil, nil
		GetBindingKey, GetMacroIndexByName = nil, nil
		StaticPopupDialogs, StaticPopup_Show = nil, nil
	end)

	local function Accept()
		assert.truthy(popup, "no popup")
		StaticPopupDialogs[popup.which].OnAccept()
		popup = nil
	end

	-- The player clicks Reload at each popup until the run ends.
	local function RunToEnd()
		for _ = 1, 10 do
			Start()
			Accept()
			if not QuickFoodBarSelfTest.suites then return end
		end
		error("the suite run never ended")
	end

	it("tests Blizzard's UI, then each installed suite alone, and puts the addons back", function()
		SlashCmdList.QUICKFOODBAR("selftest suites")
		RunToEnd()
		local tested = {}
		for _, report in ipairs(QuickFoodBarSelfTest.suitesLast) do
			tested[#tested + 1] = report.suite
			local expected = report.suite == ns.Suites.NONE and {} or { report.suite }
			assert.same(expected, report.loaded, report.suite)
		end
		assert.same({ ns.Suites.NONE, "SuiteA", "SuiteB" }, tested)
		assert.same({ SuiteA = true, SuiteB = false, Other = true }, enabled)
		assert.equals(1, QuickFoodBarSelfTest.suitesRun)
	end)

	it("fails a step whose suites did not switch", function()
		C_AddOns.SaveAddOns = function() end -- the client ignores the change
		SlashCmdList.QUICKFOODBAR("selftest suites")
		RunToEnd()
		for _, report in ipairs(QuickFoodBarSelfTest.suitesLast) do
			if report.suite ~= "SuiteA" then
				assert.is_true(report.failed > 0, report.suite)
				assert.truthy(report.problems.switch, report.suite)
			end
		end
	end)

	it("puts the addons back when stopped halfway, and runs no more steps", function()
		SlashCmdList.QUICKFOODBAR("selftest suites")
		Start()
		SlashCmdList.QUICKFOODBAR("selftest suites restore")
		assert.same({ SuiteA = true, SuiteB = false, Other = true }, enabled)
		Accept()
		local runs = QuickFoodBarSelfTest.run
		Start()
		assert.is_nil(popup)
		assert.equals(runs, QuickFoodBarSelfTest.run)
	end)

	it("switches the suites on a client that takes the character first, by name", function()
		known, characterFirst = "Tester", true
		SlashCmdList.QUICKFOODBAR("selftest suites")
		RunToEnd()
		for _, report in ipairs(QuickFoodBarSelfTest.suitesLast) do
			assert.is_nil(report.problems.switch, report.suite)
		end
		assert.same({ SuiteA = true, SuiteB = false, Other = true }, enabled)
	end)

	it("switches nothing when the client knows none of the character's names, and keeps what it tried", function()
		known = "Nobody"
		SlashCmdList.QUICKFOODBAR("selftest suites")
		assert.equals(0, reloads)
		assert.is_nil(popup)
		assert.is_nil(QuickFoodBarSelfTest.suites)
		assert.same({ SuiteA = true, SuiteB = false, Other = true }, enabled)
		assert.truthy(QuickFoodBarSelfTest.suitesProbe)
	end)

	it("says so and does not reload when no suite is installed", function()
		suites = { "NotInstalled" }
		ns.Suites.LIST = suites
		SlashCmdList.QUICKFOODBAR("selftest suites")
		assert.equals(0, reloads)
		assert.is_nil(QuickFoodBarSelfTest.suites)
	end)
end)
