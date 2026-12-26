local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")
local Buffs = require("tests.helpers.buffs")

-- The self-test checks that watch the buff items ("buffitems", "scan", "tooltips", "list", "api"):
-- they pass with such items in the bags, and fail for what they are there to catch.
local KIT = { name = "New Campfire Kit", icon = 1, classID = 0, subClassID = 8, itemLevel = 1, minLevel = 1,
	effect = "Builds a new campfire that allows cooking." }
local FODDER = { name = "Student Fodder", icon = 1, classID = 0, subClassID = 8, itemLevel = 1, minLevel = 1,
	effect = "Eat a handful and make up for lost time on the trail!" }

describe("self-test checks for buff items", function()
	local ns, ids

	-- more (optional): items to add to the bags, { [itemID] = item }. breakIt: runs after login.
	local function Run(more, breakIt)
		FakeUI.Install()
		local probe = Addon.Load({ "BuffItems", "Categories" })
		local items
		items, ids = Buffs.Items(probe)
		items[1] = FakeWoW.BREAD
		for id, item in pairs(more or {}) do items[id] = item end
		local bag = { size = 32 }
		for id in pairs(items) do bag[#bag + 1] = { itemID = id, count = 1 } end
		FakeWoW.Install({ items = items, bags = { [0] = bag } })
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
		QuickFoodBarSelfTest = { pending = { shots = false } }
		ns = Addon.Load(Addon.LoadFiles())
		FakeUI.Fire("PLAYER_LOGIN")
		if breakIt then breakIt() end
		FakeUI.Fire("PLAYER_ENTERING_WORLD")
	end

	after_each(function()
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil, nil, nil
		ReloadUI, time, date, GetBindingKey, GetMacroIndexByName, GetLocale = nil, nil, nil, nil, nil, nil
		StaticPopupDialogs, StaticPopup_Show = nil, nil
	end)

	local function Result(name)
		for _, result in ipairs(QuickFoodBarSelfTest.last.results) do
			if result.name == name then return result end
		end
		error("no result for " .. name)
	end

	it("pass with buff items in the bags", function()
		Run({ [500] = FODDER })
		for _, name in ipairs({ "buffitems", "scan", "tooltips" }) do
			local result = Result(name)
			assert.is_true(result.ok, name .. ": " .. table.concat(result.problems, "; "))
			assert.is_nil(result.data.skipped, name .. " skipped")
		end
	end)

	it("buffitems: fails for a bag item the rule picks and the list lacks, and says what to run", function()
		Run({ [501] = KIT })
		local result = Result("buffitems")
		assert.is_false(result.ok)
		local problems = table.concat(result.problems, "\n")
		assert.truthy(problems:find(KIT.name, 1, true))
		assert.truthy(problems:find("/qfb harvest", 1, true))
		assert.truthy(problems:find("scripts/harvest.sh enUS", 1, true))
	end)

	it("buffitems: saves the list's client and the running one", function()
		Run()
		local version, build = GetBuildInfo()
		assert.equals(ns.BuffItems.client, Result("buffitems").data.list)
		assert.truthy(Result("buffitems").data.client:find(build, 1, true))
		assert.truthy(Result("buffitems").data.client:find(version, 1, true))
	end)

	it("buffitems: is skipped in a client that is not English", function()
		GetLocale = function() return "deDE" end
		Run({ [501] = KIT })
		assert.is_true(Result("buffitems").ok)
		assert.truthy(Result("buffitems").data.skipped)
	end)

	it("scan: fails when item data is read for an item of no category", function()
		Run({ [500] = FODDER }, function()
			local scan = ns.Bags.Scan
			ns.Bags.Scan = function() return scan() end
		end)
		assert.is_false(Result("scan").ok)
		assert.truthy(table.concat(Result("scan").problems, "\n"):find("500", 1, true))
	end)

	it("tooltips: fails when the list reads Use texts for buff items", function()
		Run(nil, function()
			local entries = ns.App.Entries
			ns.App.Entries = function()
				local out = entries()
				for _, entry in ipairs(out) do
					if entry.buff then ns.Items.EffectText(entry.itemID) end
				end
				return out
			end
		end)
		assert.is_false(Result("tooltips").ok)
	end)

	it("list: saves, per style, the width of the pill line and of the list with every pill shown", function()
		Run()
		local data = Result("list").data
		for _, style in ipairs(ns.Skins.ORDER) do
			local all = data[style].allPills
			assert.truthy(all.tabs > 0, style)
			assert.truthy(all.list >= all.tabs and all.list >= all.rows, style)
		end
	end)

	it("api: requires the client's can-use call", function()
		Run(nil, function() C_PlayerInfo.CanUseItem = nil end)
		assert.is_false(Result("api").ok)
		assert.truthy(table.concat(Result("api").problems, "\n"):find("CanUseItem", 1, true))
	end)
end)
