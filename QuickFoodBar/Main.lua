-- WoW entry points: keybind, events and slash command. Loaded last.
-- The development tools in dev/ (ns.Diagnostics, ns.Harvest, ns.Suites, ns.DevMenu) are not in the release zip
-- (scripts/package.sh): everything here works without them.
local _, ns = ...

BINDING_HEADER_QUICKFOODBAR = ns.TITLE
BINDING_NAME_QUICKFOODBAR_OPEN = "Show consumables"

-- Read effect texts, and label them, in the client's language (the reference language when it has
-- no pack).
if GetLocale then ns.Effect.SetLocale(GetLocale()) end

-- Every entry point runs through Guard: an error shows one line in chat (and goes to the error
-- handler, so BugSack gets it) instead of silently doing nothing. The self-test saves it too.
local function Report(err)
	print("|cffff5555" .. ns.TITLE .. " error:|r " .. tostring(err))
	if ns.Diagnostics then ns.Diagnostics.LogError(err) end
	geterrorhandler()(err)
end
local function Guarded(fn)
	return ns.Guard.Wrap(fn, Report)
end

-- Opening in combat: one short chat line, once per combat (reset when combat ends).
local blockedShown = false
local function Blocked()
	if blockedShown then return end
	blockedShown = true
	print(ns.TITLE .. ": can't open in combat. WoW locks action buttons until combat ends.")
end

-- A refresh asked for while the list is open runs on the next frame, once however often it was
-- asked for in this one.
local function NextFrame(fn)
	C_Timer.After(0, Guarded(fn))
end
-- The first function closes the list: after a use (unless Options "afterUse" keeps it open) or on a
-- close click. The gear closes it and opens the settings.
ns.App.Init(ns.ListView.New(Guarded(function() ns.App.Close() end), Guarded(function()
	ns.App.Close()
	ns.SettingsPanel.Open()
end)), Blocked, NextFrame)

local onBinding = Guarded(function(keystate) ns.App.OnBinding(keystate) end)

-- Called from Bindings.xml.
function QuickFoodBar_OnBinding(keystate)
	onBinding(keystate)
end

-- Events. Some matter only while something is open, and are listened to only then: the client
-- sends them often (item data in bursts of hundreds).
local events = CreateFrame("Frame")
ns.events = events
-- While the list is open.
local LIST_EVENTS = { "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "UNIT_AURA", "WEAPON_ENCHANT_CHANGED" }
ns.LIST_EVENTS = LIST_EVENTS
local WELCOME_EVENTS = { "UPDATE_BINDINGS", "UPDATE_MACROS" } -- while the first-use window is open
local function Listen(list, on)
	for _, event in ipairs(list) do
		if on then events:RegisterEvent(event) else events:UnregisterEvent(event) end
	end
end

-- First-use window: once per login, out of combat, a moment after login (bindings are loaded by
-- then), while the list has no key and no macro and the player did not turn it off.
local welcomeChecked = false
local welcomeActions = {
	SetKey = function() ns.SettingsPanel.OpenKeybindings() end,
	PutOnActionBar = function() ns.SettingsPanel.PickUpActionButton() end,
	Dismiss = function() ns.Options.db.welcomeDismissed = true end,
	Key = function() return ns.Setup.Key() end,
	HasMacro = function() return ns.Setup.HasMacro() end,
	Style = function() return ns.Options.Get("style") end,
	SetStyle = function(style) ns.Options.db.style = style end,
	CanPreview = function() return not ns.Player.InCombat() end,
	BuffItems = function() return ns.Options.Get("buffItems") end,
	SetBuffItems = function(on) ns.Options.db.buffItems = on end,
}
local function CheckWelcome()
	if welcomeChecked or ns.Options.Get("welcomeDismissed") or ns.Player.InCombat() then return end
	welcomeChecked = true
	if ns.Setup.HasWayToOpen() then return end
	ns.WelcomeBox.Show(welcomeActions)
	-- Show in the window what is done; it stays open until Okay, so the player can set up both.
	Listen(WELCOME_EVENTS, true)
	ns.WelcomeBox.frame:HookScript("OnHide", function() Listen(WELCOME_EVENTS, false) end)
end

-- The action buttons are found once after login, in small steps, so the first press is quick.
local warmed = false

local handlers = {
	-- Saved variables and Bindings.xml are loaded by now.
	PLAYER_LOGIN = function()
		QuickFoodBarDB = ns.Options.Init(QuickFoodBarDB)
		if ns.Diagnostics then QuickFoodBarSelfTest = ns.Diagnostics.Init(QuickFoodBarSelfTest) end
		ns.SettingsPanel.Register(QuickFoodBarDB)
		ns.EditModeAnchor.Register()
	end,
	BAG_UPDATE_DELAYED = function() ns.App.OnBagsChanged() end,
	GET_ITEM_INFO_RECEIVED = function(itemID) ns.App.OnItemDataLoaded(itemID) end,
	UNIT_AURA = function(unit)
		if unit == "player" then ns.App.OnEffectsChanged() end
	end,
	WEAPON_ENCHANT_CHANGED = function() ns.App.OnEffectsChanged() end,
	-- Every loading screen. The first-use check runs after each until it has run once out of combat.
	PLAYER_ENTERING_WORLD = function()
		if not welcomeChecked then C_Timer.After(2, Guarded(CheckWelcome)) end
		if not warmed then
			warmed = true
			ns.ActionBar.Warm()
		end
		if ns.Diagnostics then ns.Diagnostics.OnEnteringWorld() end
	end,
	UPDATE_BINDINGS = function() ns.WelcomeBox.Refresh() end,
	UPDATE_MACROS = function() ns.WelcomeBox.Refresh() end,
	-- Fires just before combat lockdown, while the secure rows can still be hidden.
	PLAYER_REGEN_ENABLED = function() blockedShown = false end,
	PLAYER_REGEN_DISABLED = function()
		ns.App.OnCombatStart()
		ns.WelcomeBox.HidePreview()
	end,
}

local onDemand = {}
for _, event in ipairs(LIST_EVENTS) do onDemand[event] = true end
for _, event in ipairs(WELCOME_EVENTS) do onDemand[event] = true end
for event in pairs(handlers) do
	if not onDemand[event] then events:RegisterEvent(event) end
end
for event, handler in pairs(handlers) do handlers[event] = Guarded(handler) end
events:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)

-- The list's events, from the moment it shows until it is hidden (after its fade-out, if any).
local listFrame = ns.App.view.frame
listFrame:HookScript("OnShow", function() Listen(LIST_EVENTS, true) end)
listFrame:HookScript("OnHide", function() Listen(LIST_EVENTS, false) end)

-- /qfb dump: print class and subclass of every consumable in the bags.
-- /qfb export [itemID ...]: tooltip text of the food and drink in the bags, the spot-check items and
-- any IDs given, in a copyable box. For checking the effect parser against the real client.
local function IsFood(slot) return ns.Categories.Matches(ns.Categories.FOOD, slot) end
local function Never() return false end -- class and subclass only: no item data to load

local EXPORT_CHECK = { 4540, 159, 8766, 287964, 8952, 2680, 12217, 13724, 19696, 11951, 1401, 238638, 13810, 18269, 20062, 238641 }

local function Export(msg)
	local ids, seen = {}, {}
	local function Add(id)
		if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
	end
	for id in msg:gmatch("%d+") do Add(tonumber(id)) end
	for _, slot in ipairs(ns.Bags.Scan(IsFood)) do
		if ns.Categories.Matches(ns.Categories.FOOD, slot) then Add(slot.itemID) end
	end
	for _, id in ipairs(EXPORT_CHECK) do Add(id) end

	local version, build, _, toc = GetBuildInfo()
	local out, loading = { ns.TITLE .. " export. Client " .. tostring(version) .. " build " .. tostring(build) .. " interface " .. tostring(toc) }, 0
	for _, id in ipairs(ids) do
		out[#out + 1] = ""
		out[#out + 1] = "== " .. id .. " =="
		local lines = ns.Items.TooltipLines(id)
		if not lines then
			loading = loading + 1
			out[#out + 1] = "(loading: run /qfb export again)"
		else
			for _, line in ipairs(lines) do
				out[#out + 1] = line
				-- Show bytes outside ASCII (like non-breaking spaces) as \ddd, so they survive copying.
				local escaped = line:gsub("[\128-\255]", function(c) return "\\" .. c:byte() end)
				if escaped ~= line then out[#out + 1] = "  bytes: " .. escaped end
			end
		end
	end
	if loading > 0 then print(ns.TITLE .. ": " .. loading .. " items still loading; run /qfb export again in a moment.") end
	ns.ExportBox.Show(table.concat(out, "\n"))
end

SLASH_QUICKFOODBAR1 = "/qfb"
local toggle = Guarded(function() ns.App.Toggle() end)

SlashCmdList.QUICKFOODBAR = function(msg)
	if msg:match("^%s*$") then
		ns.SettingsPanel.Open()
	elseif msg == "help" then
		ns.HelpBox.Show(ns.SettingsPanel.HOW_TO)
	elseif msg == "toggle" then
		toggle() -- the action bar button's macro
	elseif msg:match("^export") then
		Export(msg:sub(7))
	elseif ns.Suites and (msg == "selftest suites" or msg == "selftest suites restore") then
		if msg == "selftest suites" then ns.Suites.Start() else ns.Suites.Stop() end -- for development
	elseif ns.DevMenu and msg == "dev" then
		ns.DevMenu.Toggle() -- for development: the commands above in one window
	elseif ns.Diagnostics and (msg == "selftest" or msg == "selftest shots") then
		ns.Diagnostics.Request(msg == "selftest shots") -- for development: see scripts/selftest.sh
	elseif ns.Shots and msg == "shots" then
		ns.Shots.Start() -- for development: see scripts/shots.sh
	elseif ns.Harvest and (msg == "harvest" or msg == "harvest restart") then
		ns.Harvest.Start(msg == "harvest restart") -- for development: see scripts/harvest.sh
	elseif ns.ApiDump and msg == "api" then
		ns.ApiDump.Start() -- for development: see scripts/api.sh
	elseif ns.Diagnostics and msg:match("^locale") then
		ns.Diagnostics.Preview(msg:match("^locale%s+(%a+)")) -- for development: another language's labels
	elseif msg == "dump" then
		for _, slot in ipairs(ns.Bags.Scan(Never)) do
			if slot.classID == 0 then
				print(ns.TITLE, slot.itemID, slot.name, "class", slot.classID, "subclass", slot.subClassID)
			end
		end
	else
		print(ns.TITLE .. ": set the key in Options > AddOns > " .. ns.TITLE .. " or Options > Keybindings. /qfb help shows a quick overview. /qfb dump lists consumables. /qfb export [itemIDs] shows tooltip texts to copy.")
	end
end
