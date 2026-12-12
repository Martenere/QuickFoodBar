-- Options > AddOns > ConsumableWheel. Second place to set the keybind from Bindings.xml.
local addonName, ns = ...

local SettingsPanel = {}
ns.SettingsPanel = SettingsPanel

SettingsPanel.BINDING = "CONSUMABLEWHEEL_OPEN"

local function BindingIndex(command)
	if C_KeyBindings and C_KeyBindings.GetBindingIndex then
		return C_KeyBindings.GetBindingIndex(command)
	end
	for i = 1, GetNumBindings() do
		if GetBinding(i) == command then return i end
	end
end

local function OpenKeybindings()
	Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID)
end

-- Returns "keybind" or "button": the kind of row the client supports.
function SettingsPanel.Register()
	local category, layout = Settings.RegisterVerticalLayoutCategory(addonName)
	local index = BindingIndex(SettingsPanel.BINDING)

	local kind
	if CreateKeybindingEntryInitializer and index then
		layout:AddInitializer(CreateKeybindingEntryInitializer(index, true))
		kind = "keybind"
	else
		local label = _G["BINDING_NAME_" .. SettingsPanel.BINDING]
		layout:AddInitializer(CreateSettingsButtonInitializer(label, "Set keybind", OpenKeybindings, nil, true))
		kind = "button"
	end

	Settings.RegisterAddOnCategory(category)
	return kind
end
