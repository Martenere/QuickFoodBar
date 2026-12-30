local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")

-- "/qfb selftest" through the whole addon, with a fake client that can reload: a reload loads the
-- addon again and keeps only the saved variables, as the game does.
describe("self-test in the client", function()
	local ns, reloads, screenshots, popup

	-- beforeEnter (optional): runs after login, before the player enters the world.
	local function Start(beforeEnter)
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
		-- A key is bound, so the first-use window stays away.
		GetBindingKey = function() return "F" end
		GetMacroIndexByName = function() return 0 end
		ns = Addon.Load(Addon.LoadFiles())
		FakeUI.Fire("PLAYER_LOGIN")
		if beforeEnter then beforeEnter() end
		FakeUI.Fire("PLAYER_ENTERING_WORLD")
	end

	before_each(function()
		reloads, screenshots, popup = 0, 0, nil
		-- The client's popups: the player's click on its first button runs OnAccept.
		StaticPopupDialogs = {}
		StaticPopup_Show = function(which, text) popup = { which = which, text = text } end
		ReloadUI = function() reloads = reloads + 1 end
		Screenshot = function() screenshots = screenshots + 1 end
		time, date = os.time, os.date
		QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil
		Start()
	end)

	after_each(function()
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, QuickFoodBarDB, QuickFoodBarSelfTest = nil, nil, nil, nil
		ReloadUI, Screenshot, time, date = nil, nil, nil, nil
		GetBindingKey, GetMacroIndexByName = nil, nil
		StaticPopupDialogs, StaticPopup_Show = nil, nil
	end)

	-- The player accepts the popup the run showed.
	local function Accept()
		assert.truthy(popup, "no popup")
		StaticPopupDialogs[popup.which].OnAccept()
		popup = nil
	end

	local function ResultFor(name)
		for _, result in ipairs(QuickFoodBarSelfTest.last.results) do
			if result.name == name then return result end
		end
	end

	it("reloads, runs every check after the reload, and asks for the reload that writes the report", function()
		SlashCmdList.QUICKFOODBAR("selftest")
		assert.equals(1, reloads)
		assert.is_nil(QuickFoodBarSelfTest.last)
		Start() -- the reload
		assert.equals(1, reloads) -- the client blocks ReloadUI from a timer: the player confirms it
		assert.truthy(popup.text:find(QuickFoodBarSelfTest.last.summary, 1, true))
		Accept()
		assert.equals(2, reloads)
		assert.equals(1, QuickFoodBarSelfTest.run)
		for _, check in ipairs(ns.SelfTest.list) do
			assert.truthy(ResultFor(check.name), "no result for " .. check.name)
		end
		local names = {}
		for _, entry in ipairs(ResultFor("entries").data.entries) do names[entry.name] = true end
		assert.truthy(names.Bread)
	end)

	it("runs once per request: the reload after a run does not start another", function()
		SlashCmdList.QUICKFOODBAR("selftest")
		Start()
		Accept()
		Start()
		assert.is_nil(popup)
		assert.equals(2, reloads)
		assert.equals(1, QuickFoodBarSelfTest.run)
	end)

	it("does not run on a plain reload", function()
		Start()
		assert.equals(0, reloads)
		assert.is_nil(QuickFoodBarSelfTest.last)
	end)

	local function Boom()
		ns.App.OnBinding = function() error("boom", 0) end
		QuickFoodBar_OnBinding("down")
	end

	it("saves the errors the addon reported this session", function()
		Boom()
		local found = false
		for _, e in ipairs(QuickFoodBarSelfTest.errors) do found = found or e.message:find("boom", 1, true) ~= nil end
		assert.is_true(found)
	end)

	it("fails the errors check with the errors of the session it runs in", function()
		Boom() -- the session before the reload does not count
		SlashCmdList.QUICKFOODBAR("selftest")
		Start()
		assert.is_true(ResultFor("errors").ok)
		SlashCmdList.QUICKFOODBAR("selftest")
		Start(Boom)
		assert.is_false(ResultFor("errors").ok)
		assert.truthy(table.concat(ResultFor("errors").problems, "\n"):find("boom", 1, true))
	end)

	it("waits for reference items that load late, but not for ever", function()
		local function Run(looksNeeded)
			local looks = 0
			SlashCmdList.QUICKFOODBAR("selftest")
			Start(function()
				ns.Diagnostics.TextItems = function() return { 2 } end
				ns.Diagnostics.ItemTexts = function(id)
					if id ~= 2 then return nil end
					looks = looks + 1
					return looks >= looksNeeded and { name = "Brew", complete = true } or nil
				end
			end)
			return ResultFor("texts")
		end
		assert.is_true(Run(5).ok)
		assert.is_false(Run(math.huge).ok)
	end)

	it("holds only the items the list can show against the effect table", function()
		local OTHER = 8 -- Night Dragon's Breath and the grog are consumables, but not food to the client
		local function Run(subClassID)
			SlashCmdList.QUICKFOODBAR("selftest")
			Start(function()
				ns.Diagnostics.TextItems = function() return { 2 } end
				ns.Diagnostics.ItemTexts = function(id)
					return id == 2 and { name = "Brew", use = "Restores 5 health.", spellID = -1, complete = true } or nil
				end
				C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, FakeWoW.BREAD.classID, subClassID end
			end)
			return ResultFor("table")
		end
		assert.is_true(Run(OTHER).ok)
		assert.is_false(Run(FakeWoW.BREAD.subClassID).ok)
	end)

	it("with shots, takes one screenshot per style and keeps the player's style", function()
		local style = QuickFoodBarDB.style
		SlashCmdList.QUICKFOODBAR("selftest shots")
		Start()
		assert.equals(#ns.Skins.ORDER, screenshots)
		assert.equals(#ns.Skins.ORDER, #QuickFoodBarSelfTest.last.shots)
		assert.equals(style, QuickFoodBarDB.style)
		assert.is_false(ns.App.view:IsShown())
	end)

	it("lets the open list refresh when the player's auras change while the probe collects", function()
		SlashCmdList.QUICKFOODBAR("selftest")
		Start(function()
			local after = C_Timer.After
			C_Timer.After = function(seconds, fn)
				if seconds == ns.Diagnostics.REAL_WAIT then FakeUI.Fire("UNIT_AURA", "player") end
				after(seconds, fn)
			end
		end)
		local result = ResultFor("refresh")
		assert.truthy(result.data.real.refreshes > 0, "the aura change did not refresh the list")
		assert.is_true(result.ok, table.concat(result.problems, "; "))
	end)
end)
