-- Self-test in the real client, for development: "/qfb selftest" reloads the UI (so the newest synced
-- code runs), runs every SelfTest check a moment after login, keeps the report and asks for a second
-- reload (a popup: the client blocks ReloadUI from a timer). The client writes saved variables to
-- disk only on a reload or logout, so after that reload scripts/selftest.sh can read the report. "/qfb selftest shots" also opens the list in each style and
-- takes a screenshot of it.
--
-- QuickFoodBarSelfTest (saved variables): {
--   pending = { shots } while a run waits for the reload,
--   run = how many runs have finished, last = the newest report (see Diagnostics.Finish),
--   errors = errors the addon reported in the session that wrote the file (any reload saves them),
-- }
local addonName, ns = ...

local Diagnostics = {}
ns.Diagnostics = Diagnostics

Diagnostics.DELAY = 3 -- seconds after entering the world, so item data and bindings are loaded
Diagnostics.SHOT_WAIT = 0.6 -- seconds between opening the list and the screenshot (after the intro)
Diagnostics.MAX_ERRORS = 50

local saved = {}

-- Errors before login (saved variables not loaded yet) wait here.
local errors = {}

function Diagnostics.LogError(err)
	if #errors >= Diagnostics.MAX_ERRORS then return end
	errors[#errors + 1] = { at = time and time() or 0, message = tostring(err),
		stack = debugstack and debugstack(3) or nil }
end

-- PLAYER_LOGIN: saved variables are loaded. Returns the table to keep in QuickFoodBarSelfTest.
function Diagnostics.Init(db)
	saved = db or {}
	saved.errors = errors -- this session's errors; the last session's are gone once the file is read
	return saved
end

-- "/qfb selftest [shots]": run after a reload.
function Diagnostics.Request(shots)
	saved.pending = { shots = shots or false }
	print(ns.TITLE .. ": reloading to run the self-test.")
	ReloadUI()
end

local function After(seconds, fn)
	C_Timer.After(seconds, function()
		local ok, err = pcall(fn)
		if not ok then Diagnostics.LogError(err) end
	end)
end

-- The styles the player can pick, in the settings order.
local function Styles()
	local styles = {}
	for _, style in ipairs(ns.Skins.ORDER) do styles[#styles + 1] = style end
	return styles
end

-- Open the list in `style`, call fn(view), close it and put the player's style back.
local function WithListIn(style, fn)
	local db = ns.Options.db
	local before = db.style
	db.style = style
	local ok, err = pcall(function()
		ns.App.Open()
		fn(ns.App.view)
	end)
	ns.App.view:HideNow()
	db.style = before
	if not ok then error(err, 0) end
end

-- Screenshots, one style at a time, then done().
local function Shots(report, done)
	local styles, i = Styles(), 0
	report.shots = {}
	local function Next()
		i = i + 1
		local style = styles[i]
		if not style then return done() end
		local db = ns.Options.db
		local before = db.style
		db.style = style
		ns.App.Open()
		After(Diagnostics.SHOT_WAIT, function()
			Screenshot()
			report.shots[#report.shots + 1] = { style = style, at = time() }
			After(0.4, function()
				ns.App.view:HideNow()
				db.style = before
				Next()
			end)
		end)
	end
	if ns.Player.InCombat() then
		report.shots.skipped = "in combat"
		return done()
	end
	Next()
end

-- Keep the report and ask the player to reload, so the client writes it to disk. The client allows
-- ReloadUI only from a key press or click, not from a timer, so a popup button (or Enter) does it.
function Diagnostics.Finish(report)
	saved.run = (saved.run or 0) + 1
	report.run = saved.run
	saved.last = report
	local text = ns.TITLE .. " self-test " .. report.run .. ": " .. report.summary .. "."
	print(text .. " Reload to save the report (/reload).")
	if StaticPopupDialogs and StaticPopup_Show then
		StaticPopupDialogs.QUICKFOODBAR_SELFTEST = {
			text = "%s\n\nReload to save the report?", button1 = "Reload", button2 = "Later",
			OnAccept = function() ReloadUI() end,
			timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
		}
		StaticPopup_Show("QUICKFOODBAR_SELFTEST", text)
	end
end

function Diagnostics.Run(shots)
	local version, build, buildDate, interface = GetBuildInfo()
	local result = ns.SelfTest.Run(nil, issecretvalue)
	local report = {
		at = time(), date = date("%Y-%m-%d %H:%M:%S"),
		client = { version = version, build = build, date = buildDate, interface = interface },
		summary = ns.SelfTest.Summary(result),
		passed = result.passed, failed = result.failed, results = result.results,
	}
	if shots then
		Shots(report, function() Diagnostics.Finish(report) end)
	else
		Diagnostics.Finish(report)
	end
end

-- PLAYER_ENTERING_WORLD: run a requested self-test. The request is cleared first, so a run that
-- breaks never reloads again and again.
function Diagnostics.OnEnteringWorld()
	local pending = saved.pending
	if not pending then return end
	saved.pending = nil
	After(Diagnostics.DELAY, function() Diagnostics.Run(pending.shots) end)
end

-- Checks -------------------------------------------------------------------------------------------
-- Each one saves what an agent needs to judge the addon without asking the player. Add a check here
-- for anything that can only be seen in the real client.

local SelfTest = ns.SelfTest

-- The client build and language, whether the TOC's interface number matches it, and which language
-- pack parses the effect texts (parser: the reference language when the client's has no pack).
SelfTest.Add("client", function(t)
	local version, build, _, interface = GetBuildInfo()
	local toc = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Interface")
	t.data = { version = version, build = build, interface = interface, toc = toc,
		locale = GetLocale and GetLocale(), parser = ns.EffectParser.Locale() }
	if toc then t:Expect(tonumber(toc) == interface, "TOC Interface " .. toc .. " but the client is " .. tostring(interface)) end
end)

-- WoW API the addon calls. Required: the addon breaks without it. Optional: it has a fallback.
Diagnostics.API = {
	required = {
		"C_Container.GetContainerNumSlots", "C_Container.GetContainerItemInfo", "C_Item.GetItemInfoInstant",
		"C_Item.GetItemInfo", "C_Item.RequestLoadItemDataByID", "C_Item.GetItemSpell", "C_Timer.After",
		"InCombatLockdown", "UnitLevel", "UnitPower", "UnitPowerMax", "GetCursorPosition", "GetBindingKey",
		"SetBinding", "SaveBindings", "GetCurrentBindingSet", "SetOverrideBindingClick", "ClearOverrideBindings",
		"GetMacroIndexByName", "CreateMacro", "PickupMacro", "DeleteMacro", "GetActionInfo", "ReloadUI",
		"Settings.RegisterVerticalLayoutCategory", "Settings.RegisterVerticalLayoutSubcategory",
		"Settings.RegisterAddOnSetting", "Settings.RegisterAddOnCategory", "Settings.CreateCheckbox",
		"Settings.CreateDropdown", "Settings.CreateSlider", "Settings.CreateSliderOptions",
		"Settings.CreateControlTextContainer", "Settings.OpenToCategory", "CreateSettingsButtonInitializer",
	},
	optional = {
		"C_TooltipInfo.GetItemByID", "C_Item.GetItemIconByID", "C_Item.GetItemQualityColor",
		"C_Spell.GetSpellDescription", "C_CurveUtil.CreateColorCurve", "UnitHealthPercent", "UnitPowerPercent",
		"C_EventUtils.IsEventValid", "C_Texture.GetAtlasInfo", "C_AddOns.GetAddOnMetadata", "issecretvalue",
		"EventRegistry", "EditModeManagerFrame", "Screenshot",
	},
}

local function Lookup(path)
	local value = _G
	for part in path:gmatch("[^.]+") do
		if type(value) ~= "table" then return nil end
		value = value[part]
	end
	return value
end

SelfTest.Add("api", function(t)
	t.data.missingOptional = {}
	for _, path in ipairs(Diagnostics.API.required) do
		t:Expect(Lookup(path) ~= nil, "missing " .. path)
	end
	for _, path in ipairs(Diagnostics.API.optional) do
		if Lookup(path) == nil then table.insert(t.data.missingOptional, path) end
	end
end)

-- What the bag scan sees.
SelfTest.Add("bags", function(t)
	local slots = ns.Bags.Scan()
	local food, loading = 0, 0
	for _, slot in ipairs(slots) do
		if ns.Categories.Matches(ns.Categories.FOOD, slot) then food = food + 1 end
		if slot.itemLevel == nil then loading = loading + 1 end
	end
	t.data = { slots = #slots, food = food, loading = loading }
end)

-- Every food and drink in the bags: its tooltip lines, its Use text, how the parser reads it and the
-- text the list shows. The tooltip lines are real client texts, ready to become test fixtures.
SelfTest.Add("effects", function(t)
	local seen = {}
	for _, slot in ipairs(ns.Bags.Scan()) do
		if ns.Categories.Matches(ns.Categories.FOOD, slot) and not seen[slot.itemID] then
			seen[slot.itemID] = true
			local text = ns.Items.EffectText(slot.itemID)
			local effect = ns.Effect.Parse(text)
			local item = {
				itemID = slot.itemID, name = slot.name, tooltip = ns.Items.TooltipLines(slot.itemID), text = text,
				parsed = effect, short = ns.Effect.Describe(effect, false), full = ns.Effect.Describe(effect, true),
			}
			t.data[#t.data + 1] = item
			if text and not (effect and effect.partial) then
				t:Expect(item.short ~= nil, slot.itemID .. " " .. tostring(slot.name) .. ": no text to show for \"" .. text .. "\"")
			end
		end
	end
end)

-- The entries the list would show now (App.Entries, the same call the list uses).
SelfTest.Add("entries", function(t)
	local entries = ns.App.Entries()
	t.data = { waiting = ns.App.waiting, entries = {} }
	for _, e in ipairs(entries) do
		table.insert(t.data.entries, { itemID = e.itemID, name = e.name, count = e.count, detail = e.detail,
			kind = e.kind, resource = e.resource, bonus = e.bonus })
	end
end)

-- The list opened in each style: where it is, its size, its rows, and that it is on screen.
SelfTest.Add("list", function(t)
	if ns.Player.InCombat() then
		t.data.skipped = "in combat"
		return
	end
	local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
	t.data.screen = { width = screenW, height = screenH }
	for _, style in ipairs(Styles()) do
		WithListIn(style, function(view)
			local frame = view.frame
			local left, top, width, height = frame:GetLeft(), frame:GetTop(), frame:GetWidth(), frame:GetHeight()
			local rows = {}
			for i = 1, view.used do rows[i] = view.rows[i].Name:GetText() end
			t.data[style] = { left = left, top = top, width = width, height = height, rows = rows }
			if left and top then
				local inside = left >= -1 and top <= screenH + 1 and left + width <= screenW + 1 and top - height >= -1
				t:Expect(inside, style .. ": the list is partly off screen")
			end
		end)
	end
end)

-- Errors the addon reported this session, before the self-test ran.
SelfTest.Add("errors", function(t)
	t.data = { count = #errors }
	for _, e in ipairs(errors) do t:Fail(e.message) end
end)
