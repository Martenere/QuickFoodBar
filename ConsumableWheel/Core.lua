local addonName, ns = ...

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" and name == addonName then
		ConsumableWheelDB = ConsumableWheelDB or {}
		ns.db = ConsumableWheelDB
		self:UnregisterEvent("ADDON_LOADED")
		print("|cff33ff99" .. addonName .. "|r loaded. Type /cw.")
	end
end)

SLASH_CONSUMABLEWHEEL1 = "/cw"
SlashCmdList.CONSUMABLEWHEEL = function(msg)
	print("|cff33ff99" .. addonName .. "|r: hello", msg)
end
