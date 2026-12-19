-- WoW entry points: keybind, events and slash command. Loaded last.
-- The development tools in dev/ (ns.Diagnostics, ns.Harvest) are not in the release zip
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

-- A click on a row uses the item, then the list closes. The gear closes it and opens the settings.
ns.App.Init(ns.ListView.New(Guarded(function() ns.App.Close() end), Guarded(function()
	ns.App.Close()
	ns.SettingsPanel.Open()
end)), Blocked)

local onBinding = Guarded(function(keystate) ns.App.OnBinding(keystate) end)

-- Called from Bindings.xml.
function QuickFoodBar_OnBinding(keystate)
	onBinding(keystate)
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
}
local function CheckWelcome()
	if welcomeChecked or ns.Options.Get("welcomeDismissed") or ns.Player.InCombat() then return end
	welcomeChecked = true
	if not ns.Setup.HasWayToOpen() then ns.WelcomeBox.Show(welcomeActions) end
end
-- Show in the window what is done; it stays open until Okay, so the player can set up both.
local function SetupChanged()
	ns.WelcomeBox.Refresh()
end

local handlers = {
	-- Saved variables and Bindings.xml are loaded by now.
	PLAYER_LOGIN = function()
		QuickFoodBarDB = ns.Options.Init(QuickFoodBarDB)
		if ns.Diagnostics then QuickFoodBarSelfTest = ns.Diagnostics.Init(QuickFoodBarSelfTest) end
		ns.SettingsPanel.Register(QuickFoodBarDB)
		ns.EditModeAnchor.Register()
	end,
	BAG_UPDATE_DELAYED = function() ns.App.OnBagsChanged() end,
	GET_ITEM_INFO_RECEIVED = function() ns.App.OnItemDataLoaded() end,
	PLAYER_ENTERING_WORLD = function()
		C_Timer.After(2, Guarded(CheckWelcome))
		if ns.Diagnostics then ns.Diagnostics.OnEnteringWorld() end
	end,
	UPDATE_BINDINGS = function() SetupChanged() end,
	UPDATE_MACROS = function() SetupChanged() end,
	-- Fires just before combat lockdown, while the secure rows can still be hidden.
	PLAYER_REGEN_ENABLED = function() blockedShown = false end,
	PLAYER_REGEN_DISABLED = function()
		ns.App.OnCombatStart()
		ns.WelcomeBox.HidePreview()
	end,
}

local events = CreateFrame("Frame")
for event in pairs(handlers) do events:RegisterEvent(event) end
for event, handler in pairs(handlers) do handlers[event] = Guarded(handler) end
events:SetScript("OnEvent", function(_, event) handlers[event]() end)

-- /qfb dump: print class and subclass of every consumable in the bags.
-- /qfb export [itemID ...]: tooltip text of the food and drink in the bags, the spot-check items and
-- any IDs given, in a copyable box. For checking the effect parser against the real client.
local EXPORT_CHECK = { 4540, 159, 8766, 287964, 8952, 2680, 12217, 13724, 19696, 11951, 1401, 238638, 13810, 18269, 20062, 238641 }

local function Export(msg)
	local ids, seen = {}, {}
	local function Add(id)
		if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
	end
	for id in msg:gmatch("%d+") do Add(tonumber(id)) end
	for _, slot in ipairs(ns.Bags.Scan()) do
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
	if msg == "help" then
		ns.HelpBox.Show(ns.SettingsPanel.HOW_TO)
	elseif msg == "toggle" then
		toggle() -- the action bar button's macro
	elseif msg:match("^export") then
		Export(msg:sub(7))
	elseif ns.Diagnostics and (msg == "selftest" or msg == "selftest shots") then
		ns.Diagnostics.Request(msg == "selftest shots") -- for development: see scripts/selftest.sh
	elseif ns.Harvest and (msg == "harvest" or msg == "harvest restart") then
		ns.Harvest.Start(msg == "harvest restart") -- for development: see scripts/harvest.sh
	elseif msg == "dump" then
		for _, slot in ipairs(ns.Bags.Scan()) do
			if slot.classID == 0 then
				print(ns.TITLE, slot.itemID, slot.name, "class", slot.classID, "subclass", slot.subClassID)
			end
		end
	else
		print(ns.TITLE .. ": set the key in Options > AddOns > " .. ns.TITLE .. " or Options > Keybindings. /qfb help shows a quick overview. /qfb dump lists consumables. /qfb export [itemIDs] shows tooltip texts to copy.")
	end
end
