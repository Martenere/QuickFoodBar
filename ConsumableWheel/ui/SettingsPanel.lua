-- Options > AddOns > ConsumableWheel.
--
-- The keybind row is a button that opens Blizzard's Keybindings page. Never use
-- CreateKeybindingEntryInitializer here: from addon code it taints the settings list, and then
-- Keybindings cannot change keys in combat (found by LFGForever on this client).
local addonName, ns = ...

local SettingsPanel = {}
ns.SettingsPanel = SettingsPanel

SettingsPanel.BINDING = "CONSUMABLEWHEEL_OPEN"

local function OpenKeybindings()
	Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID)
end

function SettingsPanel.Register()
	local category, layout = Settings.RegisterVerticalLayoutCategory(addonName)
	local label = _G["BINDING_NAME_" .. SettingsPanel.BINDING]
	layout:AddInitializer(CreateSettingsButtonInitializer(label, "Set keybind", OpenKeybindings, nil, false))
	Settings.RegisterAddOnCategory(category)
end
