-- WoW entry points: keybind, events and slash command. Loaded last.
local addonName, ns = ...

BINDING_HEADER_CONSUMABLEWHEEL = addonName
BINDING_NAME_CONSUMABLEWHEEL_OPEN = "Show consumables (hold)"

-- A click on a row uses the item, then the list closes.
ns.App.Init(ns.ListView.New(function() ns.App.Close() end))

-- Called from Bindings.xml.
function ConsumableWheel_OnBinding(keystate)
	ns.App.OnBinding(keystate)
end

local handlers = {
	-- Saved variables and Bindings.xml are loaded by now.
	PLAYER_LOGIN = function()
		ConsumableWheelDB = ns.Options.Init(ConsumableWheelDB)
		ns.SettingsPanel.Register(ConsumableWheelDB)
	end,
	BAG_UPDATE_DELAYED = function() ns.App.OnBagsChanged() end,
	GET_ITEM_INFO_RECEIVED = function() ns.App.OnItemDataLoaded() end,
	-- Fires just before combat lockdown, while the secure rows can still be hidden.
	PLAYER_REGEN_DISABLED = function() ns.App.OnCombatStart() end,
}

local events = CreateFrame("Frame")
for event in pairs(handlers) do events:RegisterEvent(event) end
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
