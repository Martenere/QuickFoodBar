-- Options > AddOns > ConsumableWheel.
--
-- The keybind row is a button that opens Blizzard's Keybindings page. Never use
-- CreateKeybindingEntryInitializer here: from addon code it taints the settings list, and then
-- Keybindings cannot change keys in combat (found by LFGForever on this client).
local addonName, ns = ...

local SettingsPanel = {}
ns.SettingsPanel = SettingsPanel

SettingsPanel.BINDING = "CONSUMABLEWHEEL_OPEN"

SettingsPanel.SLIDE_STEP_MIN, SettingsPanel.SLIDE_STEP_MAX, SettingsPanel.SLIDE_STEP_STEP = 10, 80, 2

SettingsPanel.STYLES = {
	{ value = "blizzlike", label = "Blizzlike", tooltip = "A classic Blizzard panel." },
	{ value = "neutral", label = "Neutral", tooltip = "Dark rows with gold accents." },
	{ value = "hypermodern", label = "Hypermodern", tooltip = "Flat, see-through rows with effect chips." },
}

SettingsPanel.KEY_MODES = {
	{ value = "hold", label = "Hold", tooltip = "Open while you hold the key." },
	{ value = "press", label = "Press once", tooltip = "Press to open. Press again, click outside or Esc to close." },
}

SettingsPanel.OPEN_AT = {
	{ value = "mouse", label = "Mouse", tooltip = "Opens at your cursor." },
	{ value = "fixed", label = "Fixed position", tooltip = "Opens at a set spot. Move it in Edit Mode." },
}

SettingsPanel.SELECT_MODES = {
	{ value = "free", label = "Free cursor", tooltip = "Point at a row and click it." },
	{ value = "slide", label = "Slide select", tooltip = "Move the mouse up or down to pick, then click." },
}

-- Tooltip of the "How to use" header: the whole list behaviour, for players who look for it.
SettingsPanel.HOW_TO = table.concat({
	"Hold your key to open the list. The best item is on top.",
	"Click a row or press 1-9 to use it.",
	"Point at a tab to filter. The mouse wheel also switches tabs.",
	"The gear opens these settings.",
}, "\n\n")

local function OpenKeybindings()
	Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID)
end

-- Put the action bar button's macro on the cursor, or say why not.
local function PickUpActionButton()
	local ok, reason = ns.ActionBar.PickUpMacro()
	if ok then
		print(addonName .. ": drop the macro on an action bar slot.")
	else
		print(addonName .. ": cannot make the action bar button (" .. reason .. ").")
	end
end

-- db: the saved options table (see core/Options.lua).
function SettingsPanel.Register(db)
	local category, layout = Settings.RegisterVerticalLayoutCategory(addonName)

	if CreateSettingsListSectionHeaderInitializer then
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("How to use", SettingsPanel.HOW_TO))
	end

	local function Dropdown(variable, key, name, modes, tooltip)
		local setting = Settings.RegisterAddOnSetting(category, variable, key, db, Settings.VarType.String, name,
			ns.Options.DEFAULTS[key])
		local function Options()
			local container = Settings.CreateControlTextContainer()
			for _, m in ipairs(modes) do container:Add(m.value, m.label, m.tooltip) end
			return container:GetData()
		end
		return Settings.CreateDropdown(category, setting, Options, tooltip)
	end

	if Settings.CreateDropdown then
		Dropdown("ConsumableWheel_Style", "style", "Style", SettingsPanel.STYLES,
			"How the list looks. Applies the next time it opens.")
	end

	local fullText = Settings.RegisterAddOnSetting(category, "ConsumableWheel_FullEffectText", "fullEffectText", db,
		Settings.VarType.Boolean, "Show full effect text", ns.Options.DEFAULTS.fullEffectText)
	Settings.CreateCheckbox(category, fullText,
		"Show the whole effect text instead of a short summary.")

	local dim = Settings.RegisterAddOnSetting(category, "ConsumableWheel_DimWhenFull", "dimWhenFull", db,
		Settings.VarType.Boolean, "Grey out wasted food and drink", ns.Options.DEFAULTS.dimWhenFull)
	Settings.CreateCheckbox(category, dim,
		"Grey out food and drink that would be wasted at full health or mana.")

	local label = _G["BINDING_NAME_" .. SettingsPanel.BINDING]
	layout:AddInitializer(CreateSettingsButtonInitializer(label, "Set keybind", OpenKeybindings,
		"Set the key in Keybindings.", false))

	local modeRow
	if Settings.CreateDropdown then
		Dropdown("ConsumableWheel_KeyMode", "keyMode", "Key behaviour", SettingsPanel.KEY_MODES,
			"How your key opens the list.")
		layout:AddInitializer(CreateSettingsButtonInitializer("Action bar button", "Put on action bar", PickUpActionButton,
			"Put a button on your action bar. Uses one macro slot.", false))
		Dropdown("ConsumableWheel_OpenAt", "openAt", "Where to open menu?", SettingsPanel.OPEN_AT,
			"Where the list appears.")
		modeRow = Dropdown("ConsumableWheel_SelectMode", "selectMode", "Selection", SettingsPanel.SELECT_MODES,
			"How you pick a row.")
	end

	if Settings.CreateSlider then
		local step = Settings.RegisterAddOnSetting(category, "ConsumableWheel_SlideStep", "slideStep", db,
			Settings.VarType.Number, "Slide distance", ns.Options.DEFAULTS.slideStep)
		local options = Settings.CreateSliderOptions(SettingsPanel.SLIDE_STEP_MIN, SettingsPanel.SLIDE_STEP_MAX,
			SettingsPanel.SLIDE_STEP_STEP)
		options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value) return value .. " px" end)
		local stepRow = Settings.CreateSlider(category, step, options,
			"Mouse distance per row in Slide select. Higher is calmer.")
		-- Indented under Selection, and greyed out unless Slide select is chosen.
		if modeRow and stepRow then
			stepRow:SetParentInitializer(modeRow, function() return db.selectMode == "slide" end)
		end
	end

	if CreateSettingsListSectionHeaderInitializer then
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Debug"))
	end
	local samples = Settings.RegisterAddOnSetting(category, "ConsumableWheel_DebugEffectTexts", "debugEffectTexts", db,
		Settings.VarType.Boolean, "Debug: sample effect texts", ns.Options.DEFAULTS.debugEffectTexts)
	Settings.CreateCheckbox(category, samples,
		"Show sample items instead of your bags, to test effect texts.")

	Settings.RegisterAddOnCategory(category)
	SettingsPanel.category = category
end

-- Open this addon's page in Options > AddOns.
function SettingsPanel.Open()
	if SettingsPanel.category then Settings.OpenToCategory(SettingsPanel.category:GetID()) end
end
