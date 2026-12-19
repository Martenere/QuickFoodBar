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
	Diagnostics.AskReload(ns.TITLE .. " self-test " .. report.run .. ": " .. report.summary .. ".")
end

-- Say `text` and ask for the reload that writes the saved variables (a popup button: the client
-- allows ReloadUI only from a key press or click).
function Diagnostics.AskReload(text)
	print(text .. " Reload to save it (/reload).")
	if StaticPopupDialogs and StaticPopup_Show then
		StaticPopupDialogs.QUICKFOODBAR_SAVE = {
			text = "%s\n\nReload to save it?", button1 = "Reload", button2 = "Later",
			OnAccept = function() ReloadUI() end,
			timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
		}
		StaticPopup_Show("QUICKFOODBAR_SAVE", text)
	end
end

-- The saved variables table (QuickFoodBarSelfTest), for the other development tools.
function Diagnostics.Saved()
	return saved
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
	-- Ask for the reference items now, so their tooltips have loaded when the checks run.
	for _, id in ipairs(Diagnostics.TextItems()) do Diagnostics.RequestItem(id) end
	After(Diagnostics.DELAY, function() Diagnostics.Run(pending.shots) end)
end

-- Reference items: the items of tests/pinned/effect_client_texts_spec.lua (every enUS wording the
-- parser knows, with its parsed effect) and of EffectSamples. Their texts in another client language
-- pair with those known results, which is what a language pack is tested against.
Diagnostics.PINNED_ITEMS = { 159, 422, 1179, 1401, 2680, 3220, 4537, 4540, 5472, 5476, 6887, 8766, 8952, 11951,
	12217, 13724, 13810, 18269, 19696, 20062, 238638, 238641, 287964 }

-- Load an item and its spell: the tooltip's Use line comes from the spell, which loads apart.
-- Returns the spell ID, or nil while the item is not loaded.
function Diagnostics.RequestItem(id)
	C_Item.RequestLoadItemDataByID(id)
	local _, spellID = C_Item.GetItemSpell(id)
	if spellID and C_Spell and C_Spell.RequestLoadSpellData then C_Spell.RequestLoadSpellData(spellID) end
	return spellID
end

-- An item's texts: { name, lines (tooltip), use (Items.EffectText), spellID, spell (description),
-- complete }. nil while the item or its spell is loading: the item data has no name yet, the
-- tooltip does not start with it (it says "Retrieving item information" meanwhile), or the item has a
-- spell but no Use line yet. With `anyway`, what there is so far (complete = false).
function Diagnostics.ItemTexts(id, anyway)
	local spellID = Diagnostics.RequestItem(id)
	local lines = ns.Items.TooltipLines(id)
	local itemName = C_Item.GetItemInfo(id)
	local cached = lines ~= nil and itemName ~= nil and lines[1] == itemName
	local prefix = ITEM_SPELL_TRIGGER_ONUSE or "Use:"
	local hasUse = false
	for _, line in ipairs(lines or {}) do hasUse = hasUse or line:sub(1, #prefix) == prefix end
	local complete = cached and (hasUse or not spellID)
	if not complete and not anyway then return nil end
	return { name = lines and lines[1], lines = lines, use = ns.Items.EffectText(id), spellID = spellID,
		spell = spellID and C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(spellID) or nil,
		complete = complete }
end

function Diagnostics.TextItems()
	local ids, seen = {}, {}
	local function Add(id)
		if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
	end
	for _, id in ipairs(Diagnostics.PINNED_ITEMS) do Add(id) end
	for _, sample in ipairs(ns.EffectSamples) do Add(sample.itemID) end
	return ids
end

-- Client strings that name stats, resources, times and number formats: a start for a language
-- pack's words. Missing ones are left out.
Diagnostics.GLOBAL_STRINGS = {
	"ITEM_SPELL_TRIGGER_ONUSE", "HEALTH", "MANA", "ENERGY", "RAGE", "DEFENSE",
	"SPELL_STAT1_NAME", "SPELL_STAT2_NAME", "SPELL_STAT3_NAME", "SPELL_STAT4_NAME", "SPELL_STAT5_NAME",
	"ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT", "ITEM_MOD_INTELLECT_SHORT",
	"ITEM_MOD_SPIRIT_SHORT", "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_SPELL_POWER_SHORT",
	"ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", "ITEM_MOD_SPELL_HEALING_DONE_SHORT", "ITEM_MOD_CRIT_RATING_SHORT",
	"ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_MANA_REGENERATION_SHORT", "ITEM_MOD_HEALTH_REGEN_SHORT",
	"SECONDS", "MINUTES", "HOURS", "SECONDS_ABBR", "MINUTES_ABBR", "HOURS_ABBR", "SPELL_DURATION_SEC",
	"SPELL_DURATION_MIN", "ITEM_COOLDOWN_TIME", "ITEM_COOLDOWN_TOTAL", "LARGE_NUMBER_SEPERATOR", "DECIMAL_SEPERATOR",
}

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

-- The reference items' tooltip lines, Use text (Items.EffectText) and spell description, and the
-- client strings, in the client's language: the data for a language pack. Fails while an item or its
-- spell is still loading: an item with a spell but no Use line (run it again).
SelfTest.Add("texts", function(t)
	t.data = { locale = GetLocale and GetLocale(), items = {}, strings = {} }
	local loading = {}
	for _, id in ipairs(Diagnostics.TextItems()) do
		local texts = Diagnostics.ItemTexts(id)
		if texts then
			t.data.items[#t.data.items + 1] = { id = id, lines = texts.lines, spellID = texts.spellID, use = texts.use,
				spell = texts.spell }
		else
			loading[#loading + 1] = id
		end
	end
	for _, name in ipairs(Diagnostics.GLOBAL_STRINGS) do t.data.strings[name] = _G[name] end
	t:Expect(#loading == 0, #loading .. " items still loading (" .. table.concat(loading, ", ") .. "): run it again")
end)

-- Errors the addon reported this session, before the self-test ran.
SelfTest.Add("errors", function(t)
	t.data = { count = #errors }
	for _, e in ipairs(errors) do t:Fail(e.message) end
end)
