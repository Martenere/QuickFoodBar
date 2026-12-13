-- WoW entry points: keybind, events and slash command. Loaded last.
local addonName, ns = ...

BINDING_HEADER_CONSUMABLEWHEEL = addonName
BINDING_NAME_CONSUMABLEWHEEL_OPEN = "Show consumables"

-- Every entry point runs through Guard: an error shows one line in chat (and goes to the error
-- handler, so BugSack gets it) instead of silently doing nothing.
local function Report(err)
	print("|cffff5555" .. addonName .. " error:|r " .. tostring(err))
	geterrorhandler()(err)
end
local function Guarded(fn)
	return ns.Guard.Wrap(fn, Report)
end

-- A click on a row uses the item, then the list closes. The gear closes it and opens the settings.
ns.App.Init(ns.ListView.New(Guarded(function() ns.App.Close() end), Guarded(function()
	ns.App.Close()
	ns.SettingsPanel.Open()
end)))

local onBinding = Guarded(function(keystate) ns.App.OnBinding(keystate) end)

-- Called from Bindings.xml.
function ConsumableWheel_OnBinding(keystate)
	onBinding(keystate)
end

-- First-use window: once per login, out of combat, a moment after login (bindings are loaded by
-- then), while the list has no key and no macro and the player did not turn it off. The debug reset
-- (Options welcomeForce) shows it once anyway.
local welcomeChecked, welcomeForced = false, false
local welcomeActions = {
	SetKey = function() ns.SettingsPanel.OpenKeybindings() end,
	PutOnActionBar = function() ns.SettingsPanel.PickUpActionButton() end,
	Dismiss = function() ns.Options.db.welcomeDismissed = true end,
}
local function CheckWelcome()
	if welcomeChecked or ns.Player.InCombat() then return end
	welcomeChecked = true
	if ns.Options.Get("welcomeForce") then
		ns.Options.db.welcomeForce, welcomeForced = false, true
		ns.WelcomeBox.Show(welcomeActions)
	elseif not ns.Options.Get("welcomeDismissed") and not ns.Setup.HasWayToOpen() then
		ns.WelcomeBox.Show(welcomeActions)
	end
end
-- Close the window once a key or the macro exists (not when the debug reset forced it).
local function SetupChanged()
	if ns.WelcomeBox.IsShown() and not welcomeForced and ns.Setup.HasWayToOpen() then ns.WelcomeBox.Hide() end
end

local handlers = {
	-- Saved variables and Bindings.xml are loaded by now.
	PLAYER_LOGIN = function()
		ConsumableWheelDB = ns.Options.Init(ConsumableWheelDB)
		ns.SettingsPanel.Register(ConsumableWheelDB)
		ns.EditModeAnchor.Register()
	end,
	BAG_UPDATE_DELAYED = function() ns.App.OnBagsChanged() end,
	GET_ITEM_INFO_RECEIVED = function() ns.App.OnItemDataLoaded() end,
	PLAYER_ENTERING_WORLD = function() C_Timer.After(2, Guarded(CheckWelcome)) end,
	UPDATE_BINDINGS = function() SetupChanged() end,
	UPDATE_MACROS = function() SetupChanged() end,
	-- Fires just before combat lockdown, while the secure rows can still be hidden.
	PLAYER_REGEN_DISABLED = function() ns.App.OnCombatStart() end,
}

local events = CreateFrame("Frame")
for event in pairs(handlers) do events:RegisterEvent(event) end
for event, handler in pairs(handlers) do handlers[event] = Guarded(handler) end
events:SetScript("OnEvent", function(_, event) handlers[event]() end)

-- /cw dump: print class and subclass of every consumable in the bags.
-- /cw export [itemID ...]: tooltip text of the food and drink in the bags, the spot-check items and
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
	local out, loading = { addonName .. " export. Client " .. tostring(version) .. " build " .. tostring(build) .. " interface " .. tostring(toc) }, 0
	for _, id in ipairs(ids) do
		out[#out + 1] = ""
		out[#out + 1] = "== " .. id .. " =="
		local lines = ns.Items.TooltipLines(id)
		if not lines then
			loading = loading + 1
			out[#out + 1] = "(loading: run /cw export again)"
		else
			for _, line in ipairs(lines) do
				out[#out + 1] = line
				-- Show bytes outside ASCII (like non-breaking spaces) as \ddd, so they survive copying.
				local escaped = line:gsub("[\128-\255]", function(c) return "\\" .. c:byte() end)
				if escaped ~= line then out[#out + 1] = "  bytes: " .. escaped end
			end
		end
	end
	if loading > 0 then print(addonName .. ": " .. loading .. " items still loading; run /cw export again in a moment.") end
	ns.ExportBox.Show(table.concat(out, "\n"))
end

SLASH_CONSUMABLEWHEEL1 = "/cw"
local toggle = Guarded(function() ns.App.Toggle() end)

SlashCmdList.CONSUMABLEWHEEL = function(msg)
	if msg == "help" then
		ns.HelpBox.Show(ns.SettingsPanel.HOW_TO)
	elseif msg == "toggle" then
		toggle() -- the action bar button's macro
	elseif msg:match("^export") then
		Export(msg:sub(7))
	elseif msg == "dump" then
		for _, slot in ipairs(ns.Bags.Scan()) do
			if slot.classID == 0 then
				print(addonName, slot.itemID, slot.name, "class", slot.classID, "subclass", slot.subClassID)
			end
		end
	else
		print(addonName .. ": set the key in Options > AddOns > " .. addonName .. " or Options > Keybindings. /cw help shows a quick overview. /cw dump lists consumables. /cw export [itemIDs] shows tooltip texts to copy.")
	end
end
