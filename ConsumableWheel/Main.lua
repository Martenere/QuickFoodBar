-- WoW entry points: keybind, events and slash command. Loaded last.
local addonName, ns = ...

BINDING_HEADER_CONSUMABLEWHEEL = addonName
BINDING_NAME_CONSUMABLEWHEEL_OPEN = "Show consumables (hold)"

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

local handlers = {
	-- Saved variables and Bindings.xml are loaded by now.
	PLAYER_LOGIN = function()
		ConsumableWheelDB = ns.Options.Init(ConsumableWheelDB)
		ns.SettingsPanel.Register(ConsumableWheelDB)
		ns.EditModeAnchor.Register()
	end,
	BAG_UPDATE_DELAYED = function() ns.App.OnBagsChanged() end,
	GET_ITEM_INFO_RECEIVED = function() ns.App.OnItemDataLoaded() end,
	-- Fires just before combat lockdown, while the secure rows can still be hidden.
	PLAYER_REGEN_DISABLED = function() ns.App.OnCombatStart() end,
}

local events = CreateFrame("Frame")
for event in pairs(handlers) do events:RegisterEvent(event) end
for event, handler in pairs(handlers) do handlers[event] = Guarded(handler) end
events:SetScript("OnEvent", function(_, event) handlers[event]() end)

-- /cw dump: print class and subclass of every consumable in the bags.
SLASH_CONSUMABLEWHEEL1 = "/cw"
SlashCmdList.CONSUMABLEWHEEL = function(msg)
	if msg == "dump" then
		for _, slot in ipairs(ns.Bags.Scan()) do
			if slot.classID == 0 then
				print(addonName, slot.itemID, slot.name, "class", slot.classID, "subclass", slot.subClassID)
			end
		end
	else
		print(addonName .. ": set the key in Options > AddOns > " .. addonName .. " or Options > Keybindings. /cw dump lists consumables.")
	end
end
