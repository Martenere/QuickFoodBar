local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")

-- The self-test's cost checks ("refresh", "scan", "tooltips", "selection"): they pass on the addon
-- as it is, and fail when it does the costly thing, so a pass in the real client means something.
local SWORD = { name = "Sword", icon = 105, classID = 2, subClassID = 7, itemLevel = 20, minLevel = 15 }
local CHECKS = { "refresh", "scan", "tooltips", "selection" }

describe("self-test cost checks", function()
	local ns

	-- breakIt (optional): runs after login, before the self-test runs.
	local function Run(breakIt)
		FakeUI.Install()
		FakeWoW.Install({
			items = { [1] = FakeWoW.BREAD, [2] = FakeWoW.WATER, [3] = SWORD },
			bags = { [0] = { size = 16, [1] = { itemID = 1, count = 3 }, [2] = { itemID = 2, count = 1 }, [3] = { itemID = 3, count = 1 } } },
		})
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
		StaticPopupDialogs, StaticPopup_Show = {}, function() end
		ReloadUI, time, date = function() end, os.time, os.date
		QuickFoodBarDB = nil
		QuickFoodBarSelfTest = { pending = { shots = false } } -- "/qfb selftest" asked for it before the reload
		ns = Addon.Load(Addon.LoadFiles())
		FakeUI.Fire("PLAYER_LOGIN")
		if breakIt then breakIt() end
		FakeUI.Fire("PLAYER_ENTERING_WORLD")
	end

	after_each(function()
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil, nil, nil
		ReloadUI, time, date, GetBindingKey, GetMacroIndexByName = nil, nil, nil, nil, nil
		StaticPopupDialogs, StaticPopup_Show = nil, nil
	end)

	local function Result(name)
		for _, result in ipairs(QuickFoodBarSelfTest.last.results) do
			if result.name == name then return result end
		end
		error("no result for " .. name)
	end

	it("pass on the addon as it is", function()
		Run()
		for _, name in ipairs(CHECKS) do
			local result = Result(name)
			assert.is_true(result.ok, name .. ": " .. table.concat(result.problems, "; "))
			assert.is_nil(result.data.skipped, name .. " skipped")
		end
	end)

	it("fail when every item event redraws the list", function()
		Run(function()
			ns.App.OnItemDataLoaded = function() if ns.App.view:IsShown() then ns.App.Refresh() end end
		end)
		assert.is_false(Result("refresh").ok)
	end)

	it("fail when the bag scan reads item data of gear", function()
		Run(function()
			local scan = ns.Bags.Scan
			ns.Bags.Scan = function() return scan() end
		end)
		assert.is_false(Result("scan").ok)
	end)

	it("fail when each open reads every tooltip again", function()
		Run(function()
			local entries = ns.App.Entries
			ns.App.Entries = function()
				local out = entries()
				for _, entry in ipairs(out) do ns.Items.EffectText(entry.itemID) end -- reads every tooltip again
				return out
			end
		end)
		assert.is_false(Result("tooltips").ok)
	end)

	it("fail when a refresh lights another row", function()
		Run(function()
			local layout = ns.App.view.Layout
			ns.App.view.Layout = function(self)
				layout(self)
				self:Select(self.rows[1])
			end
		end)
		assert.is_false(Result("selection").ok)
	end)
end)
