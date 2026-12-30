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
Diagnostics.LOAD_WAIT = 20 -- seconds more, at most, for reference items that are still loading
Diagnostics.LOAD_TICK = 0.5 -- seconds between looks at them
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

-- "/qfb locale esES": show the list as a client in that language does, until the next reload or
-- "/qfb locale". The client's own texts stay: a language without a parser pack takes its effects from
-- the table, so the way it reads them is the real one.
function Diagnostics.Preview(locale)
	local own = GetLocale and GetLocale() or ns.EffectLanguages.DEFAULT
	ns.Effect.SetLocale(locale or own)
	if not locale then
		print(ns.TITLE .. ": effects in the client's language (" .. own .. ").")
	elseif ns.EffectLanguages.labels[locale] or locale == ns.EffectLanguages.DEFAULT then
		print(ns.TITLE .. ": effects as in " .. locale .. ". /qfb locale or a reload goes back.")
	else
		print(ns.TITLE .. ": effects as in " .. locale .. ", which has no labels: English ones. Labels: "
			.. table.concat(Diagnostics.Locales(), ", ") .. ".")
	end
end

function Diagnostics.Locales()
	local locales = {}
	for locale in pairs(ns.EffectLanguages.labels) do locales[#locales + 1] = locale end
	table.sort(locales)
	return locales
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

-- Screenshots, one style at a time: the tab the list opens on, then the Buffs tab. Then done().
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
		local view = ns.App.view
		local function Close()
			view:HideNow()
			db.style = before
			Next()
		end
		local function Shoot(after)
			After(Diagnostics.SHOT_WAIT, function()
				Screenshot()
				report.shots[#report.shots + 1] = { style = style, tab = view.tab, at = time() }
				After(0.4, after)
			end)
		end
		Shoot(function()
			-- Without buff items in the bags the view stays on its own tab: one shot.
			local buffs = ns.Groups.BUFFS.key
			view:SetTab(buffs)
			if view.tab ~= buffs then return Close() end
			Shoot(Close)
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
	local suites = ns.Suites and ns.Suites.Next(report) or ""
	Diagnostics.AskReload(ns.TITLE .. " self-test " .. report.run .. ": " .. report.summary .. "." .. suites)
end

-- Say `text` and ask for the reload that writes the saved variables (a popup button: the client
-- allows ReloadUI only from a key press or click).
function Diagnostics.AskReload(text)
	print(text .. " Reload to save it (/reload).")
	if StaticPopupDialogs and StaticPopup_Show then
		StaticPopupDialogs.QUICKFOODBAR_SAVE = {
			text = "%s\n\nReload to save it?", button1 = "Reload", button2 = "Later",
			OnAccept = function() ReloadUI() end,
			timeout = 0, whileDead = true, hideOnEscape = true, enterClicksFirstButton = true, preferredIndex = 3,
		}
		StaticPopup_Show("QUICKFOODBAR_SAVE", text)
	end
end

-- The saved variables table (QuickFoodBarSelfTest), for the other development tools.
function Diagnostics.Saved()
	return saved
end

function Diagnostics.Run(shots)
	Diagnostics.Probe(function() Diagnostics.RunChecks(shots) end)
end

function Diagnostics.RunChecks(shots)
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

-- fn() once the texts of `ids` have loaded, or after `seconds`. Each look asks for the missing ones again:
-- an item's spell can be asked for only once the item itself has loaded.
local function WhenLoaded(ids, seconds, fn)
	local missing = {}
	for _, id in ipairs(ids) do
		if not Diagnostics.ItemTexts(id) then missing[#missing + 1] = id end
	end
	if #missing == 0 or seconds <= 0 then return fn() end
	After(Diagnostics.LOAD_TICK, function() WhenLoaded(missing, seconds - Diagnostics.LOAD_TICK, fn) end)
end

-- PLAYER_ENTERING_WORLD: run a requested self-test. The request is cleared first, so a run that
-- breaks never reloads again and again.
function Diagnostics.OnEnteringWorld()
	local pending = saved.pending
	if not pending then
		if ns.Suites then ns.Suites.Remind() end
		return
	end
	saved.pending = nil
	for _, id in ipairs(Diagnostics.TextItems()) do Diagnostics.RequestItem(id) end
	After(Diagnostics.DELAY, function()
		WhenLoaded(Diagnostics.TextItems(), Diagnostics.LOAD_WAIT, function() Diagnostics.Run(pending.shots) end)
	end)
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
-- complete }. nil while the item, its tooltip or its Use line is loading; with `anyway`, what there
-- is so far (complete = false).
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

-- Probe: what the open list costs ---------------------------------------------------------------
-- Runs for about 2 s before the checks (they are synchronous) and leaves its numbers in
-- Diagnostics.probe. It counts through wrappers that exist only while it runs.

Diagnostics.BURST = 300 -- synthetic events per burst, all in one frame
Diagnostics.REAL_WAIT = 1.5 -- seconds to collect the real events

local EVENT = "GET_ITEM_INFO_RECEIVED"

-- Run fn after `frames` frames (C_Timer.After(0) fires on the next frame).
local function AfterFrames(frames, fn)
	if frames <= 0 then return fn() end
	C_Timer.After(0, function() AfterFrames(frames - 1, fn) end)
end

-- Replace t[key] with a counting wrapper; returns the undo.
local function Count(t, key, onCall)
	local real = t[key]
	t[key] = function(...)
		onCall(...)
		return real(...)
	end
	return function() t[key] = real end
end

local function IsFood(slot) return ns.Categories.Matches(ns.Categories.FOOD, slot) end

local function Registered(frame, list)
	local out = {}
	for _, event in ipairs(list) do out[event] = frame:IsEventRegistered(event) and true or false end
	return out
end
-- Frames with one of these allow a refresh too: the player's auras or weapon effects changed.
local EFFECT_EVENTS = { "UNIT_AURA", "WEAPON_ENCHANT_CHANGED" }
local WELCOME_EVENTS = { "UPDATE_BINDINGS", "UPDATE_MACROS" }

function Diagnostics.Probe(done)
	local probe = { refresh = {}, scan = { lookedUp = {} }, tooltips = {}, events = {} }
	Diagnostics.probe = probe
	if ns.Player.InCombat() then
		probe.skipped = "in combat"
		return done()
	end

	local counts = { refreshes = 0, reads = 0 }
	local undo = {
		Count(ns.App, "Refresh", function() counts.refreshes = counts.refreshes + 1 end),
		Count(ns.Items, "EffectText", function() counts.reads = counts.reads + 1 end),
		Count(ns.Bags, "ItemInfo", function(id) probe.scan.lookedUp[#probe.scan.lookedUp + 1] = id end),
	}
	-- Real events, and the frames that allow a refresh: one with item data the list waited for, or
	-- with a change of the player's own auras or weapon effects.
	local watch = CreateFrame("Frame")
	local real = { events = 0, waited = 0, frames = 0 }
	local waitedFrame, effectFrame, allowedFrame = {}, {}, {}
	watch:SetScript("OnEvent", function(_, event, arg)
		local marks
		if event == EVENT then
			real.events = real.events + 1
			marks = ns.App.waitingFor[arg] and waitedFrame
		elseif event ~= "UNIT_AURA" or arg == "player" then
			marks = effectFrame
		end
		if marks then marks[real.frames], allowedFrame[real.frames] = true, true end
	end)
	watch:SetScript("OnUpdate", function() real.frames = real.frames + 1 end)

	local finished = false
	local function Finish(err)
		if finished then return end
		finished = true
		watch:UnregisterAllEvents()
		watch:SetScript("OnUpdate", nil)
		watch:SetScript("OnEvent", nil)
		for _, fn in ipairs(undo) do fn() end
		pcall(function() ns.App.view:HideNow() end)
		if err then probe.error = tostring(err) end
		probe.events.afterClose = Registered(ns.events, ns.LIST_EVENTS)
		probe.events.welcome = Registered(ns.events, WELCOME_EVENTS)
		probe.events.welcomeShown = ns.WelcomeBox.IsShown()
		done()
	end
	-- Each step runs guarded: an error ends the probe, and the checks still run.
	local function Step(fn)
		return function()
			if finished then return end
			local ok, err = pcall(fn)
			if not ok then Finish(err) end
		end
	end
	local function Fire(id)
		ns.events:GetScript("OnEvent")(ns.events, EVENT, id, true)
	end

	local entries
	local steps = {}
	-- Open: the first tooltip reads of this session, and the list's events are listened to.
	steps[1] = Step(function()
		counts.reads = 0
		ns.App.Open()
		entries = ns.App.view.entries or {}
		probe.tooltips.firstOpen = { reads = counts.reads, entries = #entries }
		probe.events.whileOpen = Registered(ns.events, ns.LIST_EVENTS)
		-- Then collect the real item data that arrives. Nothing is asked for here: extra loads would
		-- slow the reference items the "texts" check waits for.
		counts.refreshes = 0
		watch:RegisterEvent(EVENT)
		for _, event in ipairs(EFFECT_EVENTS) do watch:RegisterEvent(event) end
		C_Timer.After(Diagnostics.REAL_WAIT, steps[2])
	end)
	-- Save the real events' numbers, then send a synthetic burst for items the list does not wait for.
	steps[2] = Step(function()
		watch:UnregisterAllEvents()
		local function Frames(marks)
			local n = 0
			for _ in pairs(marks) do n = n + 1 end
			return n
		end
		probe.refresh.real = { events = real.events, frames = real.frames, waitedFrames = Frames(waitedFrame),
			effectFrames = Frames(effectFrame), allowedFrames = Frames(allowedFrame), refreshes = counts.refreshes }
		counts.refreshes = 0
		local sent, id = 0, 1
		while sent < Diagnostics.BURST do
			if not ns.App.waitingFor[id] then
				Fire(id)
				sent = sent + 1
			end
			id = id + 1
		end
		AfterFrames(2, steps[3])
	end)
	-- A synthetic burst for one item the list waits for: one refresh, on the next frame.
	steps[3] = Step(function()
		probe.refresh.others = { events = Diagnostics.BURST, refreshes = counts.refreshes }
		local id = entries[1] and entries[1].itemID or Diagnostics.PINNED_ITEMS[1]
		ns.App.waitingFor[id], ns.App.waiting = true, true -- as if its data were still loading
		counts.refreshes = 0
		for _ = 1, Diagnostics.BURST do Fire(id) end
		probe.refresh.waited = { itemID = id, events = Diagnostics.BURST, sameFrame = counts.refreshes }
		AfterFrames(2, steps[4])
	end)
	-- Close and open again: the Use texts come from the cache now.
	steps[4] = Step(function()
		probe.refresh.waited.refreshes = counts.refreshes
		ns.App.view:HideNow()
		probe.events.afterHide = Registered(ns.events, ns.LIST_EVENTS)
		counts.reads = 0
		ns.App.Open()
		local missing = 0
		for _, e in ipairs(ns.App.view.entries or {}) do
			if e.detail == nil and not e.buff then missing = missing + 1 end
		end
		probe.tooltips.secondOpen = { reads = counts.reads, entries = #(ns.App.view.entries or {}), withoutText = missing }
		Finish()
	end)
	steps[1]()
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
		"C_PlayerInfo.CanUseItem", "GetInventoryItemID", "C_UnitAuras.GetPlayerAuraBySpellID",
		"C_Item.GetWeaponEnchantInfo", "C_Item.GetItemCooldown", "GetPhysicalScreenSize",
	},
	optional = {
		"C_TooltipInfo.GetItemByID", "C_Item.GetItemIconByID", "C_Item.GetItemQualityColor",
		"C_Spell.GetSpellDescription", "C_CurveUtil.CreateColorCurve", "UnitHealthPercent", "UnitPowerPercent",
		"C_EventUtils.IsEventValid", "C_Texture.GetAtlasInfo", "C_AddOns.GetAddOnMetadata", "issecretvalue",
		"EventRegistry", "EditModeManagerFrame", "Screenshot", "GetMouseFoci", "EnumerateFrames",
		"C_AddOns.GetAddOnInfo", "C_AddOns.GetAddOnEnableState", "C_AddOns.EnableAddOn", "C_AddOns.DisableAddOn",
		"C_AddOns.IsAddOnLoaded", "C_AddOns.SaveAddOns",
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
	local slots = ns.Bags.Scan(IsFood)
	local food, loading = 0, 0
	for _, slot in ipairs(slots) do
		if IsFood(slot) then
			food = food + 1
			if slot.itemLevel == nil then loading = loading + 1 end
		end
	end
	t.data = { slots = #slots, food = food, loading = loading }
end)

-- Every food and drink in the bags: its tooltip lines, its Use text, how the parser reads it and the
-- text the list shows. The tooltip lines are real client texts, ready to become test fixtures.
SelfTest.Add("effects", function(t)
	local seen = {}
	for _, slot in ipairs(ns.Bags.Scan(IsFood)) do
		if ns.Categories.Matches(ns.Categories.FOOD, slot) and not seen[slot.itemID] then
			seen[slot.itemID] = true
			local text = ns.Items.EffectText(slot.itemID)
			local spellID = ns.Items.SpellID(slot.itemID)
			local effect = ns.Effect.Read(text, spellID)
			local item = {
				itemID = slot.itemID, spellID = spellID, name = slot.name, tooltip = ns.Items.TooltipLines(slot.itemID), text = text,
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

-- Which buff entries the list would grey now: per entry its Use spell, its aura and `active`, and every
-- effect the client lists per weapon. Never fails: inside an instance the reads may be secret.
SelfTest.Add("buffactive", function(t)
	local function Plain(v)
		if issecretvalue and issecretvalue(v) then return "<secret>" end
		return v
	end
	t.data = { dimWhenFull = ns.Options.Get("dimWhenFull"), entries = {}, weaponEffects = {} }
	for _, e in ipairs(ns.App.Entries()) do
		if e.buff then
			table.insert(t.data.entries, { itemID = e.itemID, name = e.name, kind = e.kind,
				spellID = Plain(ns.Items.SpellID(e.itemID)), active = e.active or false,
				aura = ns.Player.HasBuff(ns.Items.SpellID(e.itemID)) })
		end
	end
	if C_Item.GetWeaponEnchantInfo then
		for weaponSlot = 0, 1 do
			local ok, list = pcall(C_Item.GetWeaponEnchantInfo, weaponSlot)
			local out = { ok = ok, type = type(list) }
			if ok and type(list) == "table" and not (issecretvalue and issecretvalue(list)) then
				for i, e in ipairs(list) do
					out[i] = {}
					if type(e) == "table" then
						for k, v in pairs(e) do out[i][tostring(k)] = tostring(Plain(v)) end
					else
						out[i].value = tostring(Plain(e))
					end
				end
			elseif not ok then
				out.error = tostring(list)
			end
			t.data.weaponEffects[tostring(weaponSlot)] = out
		end
	end
end)

-- An entry of every buff kind after `entries`, so the list shows every tab.
local function WithEveryPill(entries)
	local all = {}
	for i, entry in ipairs(entries) do all[i] = entry end
	for _, category in ipairs(ns.Categories.list) do
		if category.buff then
			all[#all + 1] = { itemID = Diagnostics.PINNED_ITEMS[1], count = 1, name = category.label, kind = category.key, buff = true }
		end
	end
	return all
end

-- The list opened in each style: where it is, its size, its rows, and that it is on screen. Then
-- with every tab shown (allPills): the tab line's width and the list's.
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
			view:Render(WithEveryPill(view.entries or {}), view.category)
			t.data[style].allPills = { tabs = view.tabsWidth, list = frame:GetWidth(), rows = view.skin.metrics.rowWidth }
		end)
	end
end)

-- The probe's data for one check; false (and the reason saved) when there is none.
local function Probed(t, key)
	local probe = Diagnostics.probe
	if not probe or probe.skipped then
		t.data.skipped = probe and probe.skipped or "no probe ran"
		return false
	end
	t:Expect(probe.error == nil, "the probe stopped: " .. tostring(probe.error))
	t.data = probe[key] or {}
	return true
end

-- Item data while the list is open: refreshes only for items it waits for, at most one per frame.
-- The list's events are listened to only while it is open, the first-use window's only while it is.
SelfTest.Add("refresh", function(t)
	if not Probed(t, "refresh") then return end
	local d, events = t.data, Diagnostics.probe.events
	d.events = events
	if d.real then
		t:Expect(d.real.refreshes <= d.real.allowedFrames, d.real.refreshes .. " refreshes from " .. d.real.events
			.. " real item events, " .. d.real.waitedFrames .. " frames with an item the list waits for, "
			.. d.real.effectFrames .. " with an aura or weapon effect change")
	end
	if d.others then
		t:Expect(d.others.refreshes == 0, d.others.refreshes .. " refreshes from " .. d.others.events
			.. " events for items the list does not wait for")
	end
	if d.waited then
		t:Expect(d.waited.refreshes == 1, d.waited.refreshes .. " refreshes from " .. d.waited.events
			.. " events in one frame for an item the list waits for (expected 1)")
	end
	for _, event in ipairs(ns.LIST_EVENTS) do
		t:Expect(events.whileOpen and events.whileOpen[event], event .. " not listened to while the list is open")
		t:Expect(events.afterClose and not events.afterClose[event], event .. " still listened to after the list closed")
	end
	for _, event in ipairs(WELCOME_EVENTS) do
		t:Expect(events.welcomeShown or not events.welcome[event], event .. " listened to without the first-use window")
	end
end)

-- The bag scan reads item data (and asks the client to load it) only for items of a category.
SelfTest.Add("scan", function(t)
	if not Probed(t, "scan") then return end
	local seen, other = {}, {}
	for _, id in ipairs(t.data.lookedUp) do
		if not seen[id] then
			seen[id] = true
			local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
			if not ns.Categories.Of({ itemID = id, classID = classID, subClassID = subClassID }) then other[#other + 1] = id end
		end
	end
	t.data.slots = #ns.Bags.Scan(function() return false end)
	t.data.other = other
	t:Expect(#other == 0, "item data read for " .. #other .. " items of no category: " .. table.concat(other, ", "))
end)

-- The generated camp and weapon IDs (core/list/BuffItems.lua) against the bags: an item BuffRule
-- picks must be in the list. Only in the English client, whose texts the rule reads.
SelfTest.Add("buffitems", function(t)
	local version, build = GetBuildInfo()
	t.data = { list = ns.BuffItems.client, client = tostring(version) .. " build " .. tostring(build), missing = {} }
	if (GetLocale and GetLocale() or "enUS") ~= "enUS" then
		t.data.skipped = "the rule reads English"
		return
	end
	local seen = {}
	for _, slot in ipairs(ns.Bags.Scan(function() return false end)) do
		if not seen[slot.itemID] and ns.BuffRule.Judges(slot.classID, slot.subClassID) then
			seen[slot.itemID] = true
			local kind = ns.BuffRule.Kind(Diagnostics.ItemTexts(slot.itemID, true))
			if kind and not ns.BuffItems[kind][slot.itemID] then
				table.insert(t.data.missing, { itemID = slot.itemID, name = slot.name, kind = kind })
				t:Fail(slot.itemID .. " " .. tostring(slot.name) .. " is a " .. kind
					.. " item but not in the list: run /qfb harvest, then scripts/harvest.sh enUS")
			end
		end
	end
end)

-- The generated camp and weapon IDs are from this client build: a new build may bring items that are
-- in no bag, which "buffitems" cannot see.
SelfTest.Add("buffbuild", function(t)
	local version, build = GetBuildInfo()
	t.data = { list = ns.BuffItems.client, client = tostring(version) .. " build " .. tostring(build) }
	t:Expect(t.data.list == t.data.client, "the camp and weapon items are from client " .. tostring(t.data.list)
		.. ", this is " .. t.data.client .. ": run /qfb harvest restart, then scripts/harvest.sh enUS")
end)

-- The second open reads no tooltip for an item whose Use text it already read whole; buff entries
-- never need one.
SelfTest.Add("tooltips", function(t)
	if not Probed(t, "tooltips") then return end
	local second = t.data.secondOpen
	if second then
		t:Expect(second.reads <= second.withoutText, second.reads .. " tooltip reads on the second open, "
			.. second.withoutText .. " items without a whole Use text")
	end
end)

-- A refresh keeps what is lit: in free mode the hovered row, in slide mode the item. Lights the last
-- row (the one a reset to the first row would lose), refreshes, and compares.
SelfTest.Add("selection", function(t)
	if ns.Player.InCombat() then
		t.data.skipped = "in combat"
		return
	end
	local db = ns.Options.db
	local before = db.selectMode
	for _, mode in ipairs({ "free", "slide" }) do
		db.selectMode = mode
		local ok, err = pcall(function()
			ns.App.Open()
			local view = ns.App.view
			local d = { rows = view.used }
			t.data[mode] = d
			if view.used < 2 then
				d.skipped = "needs 2 rows"
				return
			end
			local row = view.rows[view.used]
			if mode == "slide" then
				view.slideFrom = view:CursorY() + (view.used - 0.5) * view.slideStep -- mid-step: the edge rounds either way
				view:Slide()
			else
				view.handlers.OnEnter(row)
			end
			d.before = view.selected and view.selected.entry.itemID
			ns.App.Refresh()
			if mode == "slide" then view:Slide() end -- the next frame's OnUpdate
			d.after = view.selected and view.selected.entry.itemID
			d.pick = view.pick:GetAttribute("item")
			t:Expect(d.before == row.entry.itemID, mode .. ": could not light the last row")
			t:Expect(d.after == d.before, mode .. ": lit " .. tostring(d.before) .. " before the refresh, "
				.. tostring(d.after) .. " after")
		end)
		ns.App.view:HideNow()
		if not ok then t:Fail(mode .. ": " .. tostring(err)) end
	end
	db.selectMode = before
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

-- The effect table against this client: the reference items and the food in the bags. Saves how many
-- texts fit exactly, with a new amount (changed), without XP (noXP), not at all (stale), or have no
-- record (unknown). When it fails, harvest the English texts again.
local PARTS = { "restores", "buffs", "procs", "xp", "seated", "drunk", "feast" }
local FREE = { skill = true, zone = true, action = true, source = true } -- words, in the text's language
local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not FREE[k] and not Same(v, b[k]) then return false end end
	for k in pairs(b) do if not FREE[k] and a[k] == nil then return false end end
	return true
end

-- The list can show the item. Some reference items are not food to the client, so no harvest has them.
local function Listed(id)
	local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
	return IsFood({ classID = classID, subClassID = subClassID })
end

SelfTest.Add("table", function(t)
	t.data = { exact = 0, changed = {}, noXP = {}, stale = {}, unknown = {}, differs = {} }
	local ids = Diagnostics.TextItems()
	for _, slot in ipairs(ns.Bags.Scan(IsFood)) do
		if IsFood(slot) then ids[#ids + 1] = slot.itemID end
	end
	local seen = {}
	for _, id in ipairs(ids) do
		local texts = not seen[id] and Diagnostics.ItemTexts(id)
		seen[id] = true
		if texts and texts.use and texts.spellID and Listed(id) then
			local effect = ns.EffectLive.Read(texts.use, texts.spellID)
			local entry = { id = id, spellID = texts.spellID, name = texts.name, use = texts.use }
			if not effect then
				table.insert(t.data.unknown, entry)
			elseif effect.partial and ns.EffectLex.Hole(texts.use) then
				entry.partial = effect.partial -- still loading: says nothing about the table
			elseif effect.stale then
				table.insert(t.data.stale, entry)
			else
				if effect.changed then
					table.insert(t.data.changed, entry)
				elseif ns.EffectData[texts.spellID].xp and not effect.xp then
					table.insert(t.data.noXP, entry)
				else
					t.data.exact = t.data.exact + 1
				end
				if ns.EffectParser.HasPack() then
					local parsed = ns.EffectParser.Parse(texts.use)
					for _, part in ipairs(PARTS) do
						if not Same(effect[part], parsed[part]) then
							entry.part = part
							table.insert(t.data.differs, entry)
							break
						end
					end
				end
			end
		end
	end
	for _, kind in ipairs({ "stale", "unknown", "differs" }) do
		for _, entry in ipairs(t.data[kind]) do
			t:Fail("effect table out of date (" .. kind .. "): " .. entry.id .. " " .. tostring(entry.name)
				.. ": /qfb harvest restart in the English client, then scripts/harvest.sh enUS")
		end
	end
end)

-- The action button the list opens by (the macro's, found among all frames), when the macro is on a
-- slot. Fails when a slot holds it but no shown button was found: a bar addon this does not see.
SelfTest.Add("anchor", function(t)
	local index = GetMacroIndexByName(ns.ActionBar.MACRO_NAME)
	local slots = {}
	for slot = 1, index ~= 0 and ns.ActionBar.SLOTS or 0 do
		local kind, id = GetActionInfo(slot)
		if kind == "macro" and id == index then slots[#slots + 1] = slot end
	end
	local anchor = ns.ActionBar.Anchor()
	t.data = { slots = slots, button = anchor and (anchor.frame:GetName() or "unnamed"),
		top = anchor and anchor.top, bottom = anchor and anchor.bottom, left = anchor and anchor.left,
		right = anchor and anchor.right }
	if #slots > 0 then t:Expect(anchor ~= nil, "the macro is on slot " .. slots[1] .. " but no shown button was found") end
end)

-- Errors the addon reported this session, before the self-test ran.
SelfTest.Add("errors", function(t)
	t.data = { count = #errors }
	for _, e in ipairs(errors) do t:Fail(e.message) end
end)
