-- WoW entry points: keybind, events and slash command. Loaded last.
local addonName, ns = ...

BINDING_HEADER_CONSUMABLEWHEEL = addonName
BINDING_NAME_CONSUMABLEWHEEL_OPEN = "Show wheel (hold)"

ns.App.Init(ns.WheelView.New())

-- Called from Bindings.xml.
function ConsumableWheel_OnBinding(keystate)
	ns.App.OnBinding(keystate)
end

local handlers = {
	-- Bindings.xml is loaded by now, so the settings row can find the binding.
	PLAYER_LOGIN = function() ns.SettingsPanel.Register() end,
	BAG_UPDATE_DELAYED = function() ns.App.OnBagsChanged() end,
	GET_ITEM_INFO_RECEIVED = function() ns.App.OnItemDataLoaded() end,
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
