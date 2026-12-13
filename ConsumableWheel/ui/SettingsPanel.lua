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
	{ value = "blizzlike", label = "Blizzlike", tooltip = "One Blizzard panel with a title, item slot icons, action bar hotkeys and the quest log highlight." },
	{ value = "neutral", label = "Neutral", tooltip = "Separate dark brown rows with Blizzard gold and key caps beside them." },
	{ value = "hypermodern", label = "Hypermodern", tooltip = "Floating slim rows with round icons, effect chips and a cyan tab control." },
}

SettingsPanel.KEY_MODES = {
	{ value = "hold", label = "Hold", tooltip = "The list shows while you hold the key." },
	{ value = "press", label = "Press once", tooltip = "Press the key to open the list; it stays open. A click outside the list (it still reaches the world), a right-click on a row, Escape or the key again closes it." },
}

SettingsPanel.OPEN_AT = {
	{ value = "mouse", label = "Mouse", tooltip = "The strongest item opens under the cursor." },
	{ value = "fixed", label = "Fixed position", tooltip = "The list opens at one place: the middle of the screen until you move it in Edit Mode." },
}

SettingsPanel.SELECT_MODES = {
	{ value = "free", label = "Free cursor", tooltip = "Point at a row and click it." },
	{ value = "slide", label = "Slide select", tooltip = "Move the mouse up or down to highlight an item. Click anywhere on screen to use the highlighted item." },
}

-- The quick overview (HelpBox): the whole list behaviour, for players who look for it.
SettingsPanel.HOW_TO = {
	"Hold your key to show the list; release it to close without using anything. (Key behaviour: Press once keeps it open; then a click outside it, Escape or the key closes it.)",
	"The strongest item opens under the cursor (or at a fixed position, see Where to open menu); the rest follow below.",
	"Click a row, or press 1-9, to use it.",
	"Tabs: point at All, Food or Drink to filter. The mouse wheel changes tab anywhere while the list is open.",
	"Every open starts on All. The gear opens this page.",
}

function SettingsPanel.OpenKeybindings()
	Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID)
end
local OpenKeybindings = SettingsPanel.OpenKeybindings

-- Put the action bar button's macro on the cursor, or say why not.
function SettingsPanel.PickUpActionButton()
	local ok, reason = ns.ActionBar.PickUpMacro()
	if ok then
		print(addonName .. ": drop the macro on an action bar slot.")
	else
		print(addonName .. ": cannot make the action bar button (" .. reason .. ").")
	end
end
local PickUpActionButton = SettingsPanel.PickUpActionButton

-- db: the saved options table (see core/Options.lua).
function SettingsPanel.Register(db)
	-- Pages: the main page (what everyone needs), then Advanced and Debug as its children. A page is
	-- { category, layout }. On clients without sub-pages, the children become headings on the main page.
	local mainCategory, mainLayout = Settings.RegisterVerticalLayoutCategory(addonName)
	local main = { category = mainCategory, layout = mainLayout }

	-- Section heading; `tooltip` shows when hovered (on clients that support it).
	local function Header(page, name, tooltip)
		if CreateSettingsListSectionHeaderInitializer then
			page.layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(name, tooltip))
		end
	end

	local function Button(page, label, text, onClick, tooltip)
		page.layout:AddInitializer(CreateSettingsButtonInitializer(label, text, onClick, tooltip, false))
	end

	local function Dropdown(page, variable, key, name, modes, tooltip)
		if not Settings.CreateDropdown then return nil end
		local setting = Settings.RegisterAddOnSetting(page.category, variable, key, db, Settings.VarType.String, name,
			ns.Options.DEFAULTS[key])
		local function Options()
			local container = Settings.CreateControlTextContainer()
			for _, m in ipairs(modes) do container:Add(m.value, m.label, m.tooltip) end
			return container:GetData()
		end
		return Settings.CreateDropdown(page.category, setting, Options, tooltip)
	end

	local function Checkbox(page, variable, key, name, tooltip)
		local setting = Settings.RegisterAddOnSetting(page.category, variable, key, db, Settings.VarType.Boolean, name,
			ns.Options.DEFAULTS[key])
		return Settings.CreateCheckbox(page.category, setting, tooltip)
	end

	local function Child(name)
		if Settings.RegisterVerticalLayoutSubcategory then
			local category, layout = Settings.RegisterVerticalLayoutSubcategory(mainCategory, name)
			return { category = category, layout = layout }
		end
		Header(main, name)
		return main
	end

	-- Main page. Without a key or the action bar button the addon does nothing, so that comes first.
	Header(main, "Open the list")
	Button(main, "Quick overview", "Show", function() ns.HelpBox.Toggle(SettingsPanel.HOW_TO) end,
		"How the list works, in a few lines.")
	Button(main, _G["BINDING_NAME_" .. SettingsPanel.BINDING], "Set keybind", OpenKeybindings,
		"Opens Keybindings. Hold the key to show the list; release it to close.")
	Button(main, "Action bar button", "Put on action bar", PickUpActionButton,
		"Puts a ConsumableWheel macro on your cursor: drop it on an action bar slot. Pressing the slot opens the list next to it; pressing it again closes it. Uses one account macro slot.")
	Header(main, "Look")
	Dropdown(main, "ConsumableWheel_Style", "style", "Style", SettingsPanel.STYLES,
		"Blizzlike: one Blizzard panel, like the game's own windows.\n\nNeutral: separate dark brown rows with gold.\n\nHypermodern: floating slim rows with effect chips and a cyan accent.\n\nShows the next time the list opens.")

	Settings.RegisterAddOnCategory(mainCategory)
	SettingsPanel.category = mainCategory

	-- Advanced: how the list opens and picks, and text details. Every default works without a visit.
	local advanced = Child("Advanced")
	Header(advanced, "Open the list")
	Dropdown(advanced, "ConsumableWheel_KeyMode", "keyMode", "Key behaviour", SettingsPanel.KEY_MODES,
		"Hold: the list shows while you hold the key.\n\nPress once: a press opens the list and it stays open; a click outside the list (it still reaches the world), a right-click on a row, Escape or the key again closes it. Left-click on a row uses it in both.")
	Dropdown(advanced, "ConsumableWheel_OpenAt", "openAt", "Where to open menu?", SettingsPanel.OPEN_AT,
		"Mouse: the strongest item opens under the cursor.\n\nFixed position: the list opens at one place, the middle of the screen until you move it. To move it, open Edit Mode (Game Menu > Edit Mode) and drag the ConsumableWheel box.")
	Header(advanced, "Pick an item")
	local modeRow = Dropdown(advanced, "ConsumableWheel_SelectMode", "selectMode", "Selection", SettingsPanel.SELECT_MODES,
		"Free cursor: point at a row and click it.\n\nSlide select: move the mouse up or down to highlight an item. Click anywhere on screen to use the highlighted item. Release the key to cancel.")
	if Settings.CreateSlider then
		local step = Settings.RegisterAddOnSetting(advanced.category, "ConsumableWheel_SlideStep", "slideStep", db,
			Settings.VarType.Number, "Slide distance", ns.Options.DEFAULTS.slideStep)
		local options = Settings.CreateSliderOptions(SettingsPanel.SLIDE_STEP_MIN, SettingsPanel.SLIDE_STEP_MAX,
			SettingsPanel.SLIDE_STEP_STEP)
		options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value) return value .. " px" end)
		local stepRow = Settings.CreateSlider(advanced.category, step, options,
			"Slide select: how far the mouse moves to light the next row. Higher is calmer.")
		-- Indented under Selection, and greyed out unless Slide select is chosen.
		if modeRow and stepRow then
			stepRow:SetParentInitializer(modeRow, function() return db.selectMode == "slide" end)
		end
	end
	Header(advanced, "Text")
	Checkbox(advanced, "ConsumableWheel_FullEffectText", "fullEffectText", "Show full effect text",
		"Off: a short summary under each item name, like \"875 HP (32/s) · +12 Sta/Spi\". On: the whole effect text.")
	Checkbox(advanced, "ConsumableWheel_DimWhenFull", "dimWhenFull", "Grey out wasted food and drink",
		"Grey out food and drink that would be wasted at full health or mana.")

	-- Debug: for checking the addon, out of the way of normal use.
	local debug = Child("Debug")
	Checkbox(debug, "ConsumableWheel_DebugEffectTexts", "debugEffectTexts", "Debug: sample effect texts",
		"On: the list shows sample items with known effect texts (one plain, then the hard wordings and two half-loaded ones) instead of your bags, to check how the effect text is read. Clicking a row still uses that item if it is in your bags. Turn off for normal use.")
	debug.layout:AddInitializer(CreateSettingsButtonInitializer("First-use window", "Reset first time window",
		function()
			local ok, reason = ns.Setup.Reset()
			if not ok then
				print(addonName .. ": cannot reset (" .. reason .. ").")
				return
			end
			db.welcomeDismissed = false
			print(addonName .. ": key and action bar macro removed. /reload to see the first-use window.")
		end, "Removes your key and action bar macro for this addon and undoes \"Don't show this again\", as on a fresh install. Then /reload.", false))
end

-- Open this addon's page in Options > AddOns.
function SettingsPanel.Open()
	if SettingsPanel.category then Settings.OpenToCategory(SettingsPanel.category:GetID()) end
end
