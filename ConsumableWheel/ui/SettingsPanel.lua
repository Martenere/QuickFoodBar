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

SettingsPanel.SELECT_MODES = {
	{ value = "free", label = "Free cursor", tooltip = "Point at a row and click it." },
	{ value = "slide", label = "Slide select", tooltip = "Move the mouse up or down to light a row, then click anywhere to use it." },
}

-- Tooltip of the "How to use" header: the whole list behaviour, for players who look for it.
SettingsPanel.HOW_TO = table.concat({
	"Hold your key to show the list; release it to close without using anything.",
	"The strongest item opens under the cursor, the rest follow below.",
	"Click a row, or press 1-9, to use it.",
	"Tabs: point at All, Food or Drink to filter. The mouse wheel changes tab anywhere while the list is open.",
	"Every open starts on All. The gear opens this page.",
}, "\n\n")

local function OpenKeybindings()
	Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID)
end

-- db: the saved options table (see core/Options.lua).
function SettingsPanel.Register(db)
	local category, layout = Settings.RegisterVerticalLayoutCategory(addonName)

	if CreateSettingsListSectionHeaderInitializer then
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("How to use", SettingsPanel.HOW_TO))
	end

	local fullText = Settings.RegisterAddOnSetting(category, "ConsumableWheel_FullEffectText", "fullEffectText", db,
		Settings.VarType.Boolean, "Show full effect text", ns.Options.DEFAULTS.fullEffectText)
	Settings.CreateCheckbox(category, fullText,
		"Off: a short summary under each item name, like \"875 HP (32/s) · +12 Sta/Spi\". On: the whole effect text.")

	local label = _G["BINDING_NAME_" .. SettingsPanel.BINDING]
	layout:AddInitializer(CreateSettingsButtonInitializer(label, "Set keybind", OpenKeybindings,
		"Opens Keybindings. Hold the key to show the list; release it to close.", false))
	local modeRow
	if Settings.CreateDropdown then
		local mode = Settings.RegisterAddOnSetting(category, "ConsumableWheel_SelectMode", "selectMode", db,
			Settings.VarType.String, "Selection", ns.Options.DEFAULTS.selectMode)
		local function Options()
			local container = Settings.CreateControlTextContainer()
			for _, m in ipairs(SettingsPanel.SELECT_MODES) do container:Add(m.value, m.label, m.tooltip) end
			return container:GetData()
		end
		modeRow = Settings.CreateDropdown(category, mode, Options,
			"Free cursor: point at a row and click it.\n\nSlide select: move the mouse up or down to light a row, then click anywhere to use it. Release the key to cancel.")
	end

	if Settings.CreateSlider then
		local step = Settings.RegisterAddOnSetting(category, "ConsumableWheel_SlideStep", "slideStep", db,
			Settings.VarType.Number, "Slide distance", ns.Options.DEFAULTS.slideStep)
		local options = Settings.CreateSliderOptions(SettingsPanel.SLIDE_STEP_MIN, SettingsPanel.SLIDE_STEP_MAX,
			SettingsPanel.SLIDE_STEP_STEP)
		options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value) return value .. " px" end)
		local stepRow = Settings.CreateSlider(category, step, options,
			"Slide select: how far the mouse moves to light the next row. Higher is calmer.")
		-- Indented under Selection, and greyed out unless Slide select is chosen.
		if modeRow and stepRow then
			stepRow:SetParentInitializer(modeRow, function() return db.selectMode == "slide" end)
		end
	end

	Settings.RegisterAddOnCategory(category)
	SettingsPanel.category = category
end

-- Open this addon's page in Options > AddOns.
function SettingsPanel.Open()
	if SettingsPanel.category then Settings.OpenToCategory(SettingsPanel.category:GetID()) end
end
