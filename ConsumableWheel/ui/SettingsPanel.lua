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

-- db: the saved options table (see core/Options.lua).
function SettingsPanel.Register(db)
	local category, layout = Settings.RegisterVerticalLayoutCategory(addonName)

	local fullText = Settings.RegisterAddOnSetting(category, "ConsumableWheel_FullEffectText", "fullEffectText", db,
		Settings.VarType.Boolean, "Show full effect text", ns.Options.DEFAULTS.fullEffectText)
	Settings.CreateCheckbox(category, fullText,
		"Off: a short summary next to each item, like \"875 HP (32/s) · +12 Sta/Spi\". On: the whole effect text.")

	local label = _G["BINDING_NAME_" .. SettingsPanel.BINDING]
	layout:AddInitializer(CreateSettingsButtonInitializer(label, "Set keybind", OpenKeybindings, nil, false))
	Settings.RegisterAddOnCategory(category)
end
