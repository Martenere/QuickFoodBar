-- WoW entry points: keybind, events and slash command. Loaded last.
local addonName, ns = ...

BINDING_HEADER_CONSUMABLEWHEEL = addonName
BINDING_NAME_CONSUMABLEWHEEL_OPEN = "Show wheel (hold)"

ns.App.Init(ns.WheelView.New())

-- Called from Bindings.xml.
function ConsumableWheel_OnBinding(keystate)
	ns.App.OnBinding(keystate)
end

local events = CreateFrame("Frame")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:SetScript("OnEvent", function()
	ns.App.OnBagsChanged()
end)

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
		print(addonName .. ": set the key in Options > Keybindings > " .. addonName .. ". /cw dump lists consumables.")
	end
end
