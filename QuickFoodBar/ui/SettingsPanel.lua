-- Options > AddOns > QuickFoodBar.
--
-- The keybind row is a button that opens Blizzard's Keybindings page. Never use
-- CreateKeybindingEntryInitializer here: from addon code it taints the settings list, and then
-- Keybindings cannot change keys in combat (found by LFGForever on this client).
local _, ns = ...

local SettingsPanel = {}
ns.SettingsPanel = SettingsPanel

SettingsPanel.BINDING = "QUICKFOODBAR_OPEN"

SettingsPanel.SLIDE_STEP_MIN, SettingsPanel.SLIDE_STEP_MAX, SettingsPanel.SLIDE_STEP_STEP = 10, 80, 2

SettingsPanel.STYLES = {
	{ value = "blizzlike", label = "Blizzlike", tooltip = "One Blizzard panel with a title, item slot icons, action bar hotkeys and the quest log highlight." },
	{ value = "neutral", label = "Neutral", tooltip = "Separate dark brown rows with Blizzard gold and key caps beside them." },
	{ value = "hypermodern", label = "Hypermodern", tooltip = "Floating slim rows with round icons, effect chips and a cyan tab control." },
}

SettingsPanel.ACCENTS = {
	{ value = "cyan", label = "Cyan" },
	{ value = "gold", label = "Gold" },
	{ value = "purple", label = "Purple" },
	{ value = "custom", label = "Custom", tooltip = "The colour from Pick colour." },
}

-- The Blizzlike looks (see skins/Blizzlike.lua).
SettingsPanel.BLIZZLIKE_VARIANTS = {
	{ value = "current", label = "Standard", tooltip = "Dimmed tooltip border, quest log highlight." },
	{ value = "dialog", label = "Dialog", tooltip = "Game Menu border with the title on the gold banner." },
	{ value = "tooltip", label = "Tooltip", tooltip = "Item tooltip: bright border on dark blue, no dividers." },
	{ value = "actionbar", label = "Action bar", tooltip = "The main action bar: plain dark bar with a bronze edge, gold square hover on the icon." },
}

SettingsPanel.KEY_MODES = {
	{ value = "hold", label = "Hold", tooltip = "The list shows while you hold the key." },
	{ value = "press", label = "Press once", tooltip = "Press the key to open the list; it stays open. A click outside the list (it still reaches the world), a right-click on a row, Escape or the key again closes it." },
}

SettingsPanel.AFTER_USE = {
	{ value = "close", label = "Close the list" },
	{ value = "buffs", label = "Stay open for buff items", tooltip = "Food and drink still close it." },
	{ value = "open", label = "Stay open" },
}

SettingsPanel.OPEN_AT = {
	{ value = "mouse", label = "Follow the mouse", tooltip = "The strongest item opens under the cursor." },
	{ value = "fixed", label = "Fixed spot", tooltip = "The list opens at one spot: the middle of the screen until you move it in Edit Mode." },
}

SettingsPanel.SELECT_MODES = {
	{ value = "free", label = "Free cursor", tooltip = "Point at a row and click it." },
	{ value = "slide", label = "Slide select", tooltip = "Move the mouse up or down to highlight an item. Click anywhere on screen to use the highlighted item." },
}

-- The checkbox of Options "buffItems", here and in the first-use window.
SettingsPanel.BUFF_ITEMS = {
	label = "Show buff items",
	names = "Elixirs, flasks, scrolls, weapon and camp items",
	tooltip = "On: elixirs, flasks, scrolls, weapon stones and oils, and camp items in your bags are listed under a Buffs tab after Food and Drink. Off: food and drink only. Each kind can be turned off under Items.\n\nShows the next time the list opens.",
}

-- One checkbox per kind of buff item: `key` is the Options key its category names (Categories `option`).
SettingsPanel.BUFF_KINDS = {
	{ key = "buffElixir", label = "Show elixirs", tooltip = "Elixirs and flasks are listed under the Buffs tab.\n\nShows the next time the list opens." },
	{ key = "buffScroll", label = "Show scrolls", tooltip = "Scrolls are listed under the Buffs tab.\n\nShows the next time the list opens." },
	{ key = "buffWeapon", label = "Show weapon items", tooltip = "Sharpening stones, weightstones, oils and poisons are listed under the Buffs tab.\n\nShows the next time the list opens." },
	{ key = "buffCamp", label = "Show camp items", tooltip = "Campfire kits and camp items are listed under the Buffs tab.\n\nShows the next time the list opens." },
}

-- The quick overview (HelpBox): the whole list behaviour, for players who look for it.
SettingsPanel.HOW_TO = {
	"Hold your key to open the list. Let go to close it.",
	"Or put a button on your action bar: Settings > Put on action bar.",
	"Your best food or drink opens right under your mouse. For a fixed spot instead, set List position on screen in Settings > Advanced.",
	"Click an item, or press 1-9, to use it.",
	"Using several in a row? Set After using an item to Stay open in Settings > Advanced.",
	"Point at a tab (All, Food, Drink, Buffs) to filter. Or scroll the mouse wheel.",
	"Buffs holds your elixirs, scrolls, weapon and camp items, when you carry any.",
	"Click the gear for settings.",
	"Rather tap than hold? Set Key behaviour to Press once.",
}

function SettingsPanel.OpenKeybindings()
	Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID)
end
local OpenKeybindings = SettingsPanel.OpenKeybindings

-- Put the action bar button's macro on the cursor, or say why not.
function SettingsPanel.PickUpActionButton()
	local ok, reason = ns.ActionBar.PickUpMacro()
	if ok then
		print(ns.TITLE .. ": drop the macro on an action bar slot.")
	else
		print(ns.TITLE .. ": cannot make the action bar button (" .. reason .. ").")
	end
end
local PickUpActionButton = SettingsPanel.PickUpActionButton

-- db: the saved options table (see core/Options.lua).
function SettingsPanel.Register(db)
	-- Pages: the main page (what everyone needs), then Advanced and Debug as its children. A page is
	-- { category, layout }. On clients without sub-pages, the children become headings on the main page.
	local mainCategory, mainLayout = Settings.RegisterVerticalLayoutCategory(ns.TITLE)
	local main = { category = mainCategory, layout = mainLayout }
	local settings = {} -- every registered setting, to show the defaults after a reset
	local function Register(category, variable, key, varType, name)
		local setting = Settings.RegisterAddOnSetting(category, variable, key, db, varType, name, ns.Options.DEFAULTS[key])
		settings[#settings + 1] = { setting = setting, key = key }
		return setting
	end

	-- Section heading; `tooltip` shows when hovered (on clients that support it).
	local function Header(page, name, tooltip)
		if CreateSettingsListSectionHeaderInitializer then
			page.layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(name, tooltip))
		end
	end

	local function Button(page, label, text, onClick, tooltip)
		local row = CreateSettingsButtonInitializer(label, text, onClick, tooltip, false)
		page.layout:AddInitializer(row)
		return row
	end

	local function Dropdown(page, variable, key, name, modes, tooltip)
		if not Settings.CreateDropdown then return nil end
		local setting = Register(page.category, variable, key, Settings.VarType.String, name)
		local function Options()
			local container = Settings.CreateControlTextContainer()
			for _, m in ipairs(modes) do container:Add(m.value, m.label, m.tooltip) end
			return container:GetData()
		end
		return Settings.CreateDropdown(page.category, setting, Options, tooltip)
	end

	-- Returns the row and its setting.
	local function Checkbox(page, variable, key, name, tooltip)
		local setting = Register(page.category, variable, key, Settings.VarType.Boolean, name)
		return Settings.CreateCheckbox(page.category, setting, tooltip), setting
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
	Dropdown(main, "QuickFoodBar_KeyMode", "keyMode", "Key behaviour", SettingsPanel.KEY_MODES,
		"Hold: the list shows while you hold the key.\n\nPress once: a press opens the list and it stays open; a click outside the list (it still reaches the world), a right-click on a row, Escape or the key again closes it. Left-click on a row uses it in both.")
	Button(main, "Action bar button", "Put on action bar", PickUpActionButton,
		"Puts a QuickFoodBar macro on your cursor: drop it on an action bar slot. Click it to open the list; click again to close. Uses one account macro slot.")
	Header(main, "Look")
	Dropdown(main, "QuickFoodBar_Style", "style", "Style", SettingsPanel.STYLES,
		"Blizzlike: one Blizzard panel, like the game's own windows.\n\nNeutral: separate dark brown rows with gold.\n\nHypermodern: floating slim rows with effect chips and a cyan accent.\n\nShows the next time the list opens.")
	Header(main, "Items")
	local _, buffItems = Checkbox(main, "QuickFoodBar_BuffItems", "buffItems", SettingsPanel.BUFF_ITEMS.label,
		SettingsPanel.BUFF_ITEMS.tooltip)

	Settings.RegisterAddOnCategory(mainCategory)
	SettingsPanel.category = mainCategory

	-- Advanced: how the list opens and picks, and text details. Every default works without a visit.
	local advanced = Child("Advanced")
	Header(advanced, "Open the list")
	Dropdown(advanced, "QuickFoodBar_OpenAt", "openAt", "List position on screen", SettingsPanel.OPEN_AT,
		"Follow the mouse: the strongest item opens under the cursor.\n\nFixed spot: the list opens at one spot, the middle of the screen until you move it. To move it, open Edit Mode (Game Menu > Edit Mode) and drag the QuickFoodBar box.")
	Checkbox(advanced, "QuickFoodBar_ButtonByBar", "buttonByBar", "Action bar button opens by bar",
		"Off: the action bar button opens the list at List position on screen. With Follow the mouse, a click opens it by the bar.\n\nOn: the button always opens the list by the bar.\n\nThe QuickFoodBar keybind is not affected.")
	Checkbox(advanced, "QuickFoodBar_Instant", "instant", "Show instantly",
		"On: the list shows and hides at once, with no animation. Off: it fades in and out.")
	Dropdown(advanced, "QuickFoodBar_AfterUse", "afterUse", "After using an item", SettingsPanel.AFTER_USE,
		"Keep the list open to use several items in a row.\n\nCamp items always close it.")
	Header(advanced, "Pick an item")
	local modeRow = Dropdown(advanced, "QuickFoodBar_SelectMode", "selectMode", "Selection", SettingsPanel.SELECT_MODES,
		"Free cursor: point at a row and click it.\n\nSlide select: move the mouse up or down to highlight an item. Click anywhere on screen to use the highlighted item. Release the key to cancel.")
	if Settings.CreateSlider then
		local step = Register(advanced.category, "QuickFoodBar_SlideStep", "slideStep", Settings.VarType.Number,
			"Slide distance")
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
	Checkbox(advanced, "QuickFoodBar_FullEffectText", "fullEffectText", "Show full effect text",
		"Off: a short summary under each item name, like \"875 HP (32/s) · +12 Sta/Spi\". On: the whole effect text.")
	Checkbox(advanced, "QuickFoodBar_DimWhenFull", "dimWhenFull", "Grey out wasted items",
		"Grey out food and drink that would be wasted at full health or mana, and buff items whose effect is already active.")

	-- Items: what the list shows besides food and drink.
	-- The main page's setting again on a page of its own, so both rows show one value.
	if Settings.RegisterVerticalLayoutSubcategory then
		local items = Child("Items")
		local masterRow = Settings.CreateCheckbox(items.category, buffItems, SettingsPanel.BUFF_ITEMS.tooltip)
		for _, kind in ipairs(SettingsPanel.BUFF_KINDS) do
			local variable = "QuickFoodBar_" .. kind.key:gsub("^%l", string.upper)
			local row = Checkbox(items, variable, kind.key, kind.label, kind.tooltip)
			if row and row.SetParentInitializer then
				row:SetParentInitializer(masterRow, function() return db.buffItems end)
			end
		end
	end

	-- Style: options of one style each, greyed out unless that style is chosen.
	local style = Child("Style")
	Header(style, "Blizzlike")
	local variantRow = Dropdown(style, "QuickFoodBar_BlizzlikeVariant", "blizzlikeVariant", "Blizzlike look",
		SettingsPanel.BLIZZLIKE_VARIANTS, "Which Blizzard window the Blizzlike style looks like. Only for the Blizzlike style.\n\nShows the next time the list opens.")
	-- Greyed out unless Style is Blizzlike.
	if variantRow and variantRow.AddModifyPredicate then
		variantRow:AddModifyPredicate(function() return db.style == "blizzlike" end)
	end

	Header(style, "Hypermodern")
	local accentRow = Dropdown(style, "QuickFoodBar_AccentColor", "accentColor", "Accent colour", SettingsPanel.ACCENTS,
		"The Hypermodern highlight colour: the hovered row, the active tab and the hotkey. Only for the Hypermodern style.\n\nShows the next time the list opens.")
	-- The accent choice, also on the open page.
	local function SetAccent(choice)
		for _, s in ipairs(settings) do
			if s.key == "accentColor" and s.setting.SetValue then s.setting:SetValue(choice) end
		end
		db.accentColor = choice
	end
	-- A custom colour: saved as a code, and the dropdown goes to Custom.
	local function SetCustom(color)
		db.accentCustom = ns.Options.Hex(color)
		SetAccent("custom")
	end
	local pickRow = Button(style, "Custom colour", "Pick colour", function()
		local choice, code = db.accentColor, db.accentCustom
		SettingsPanel.PickColor(ns.Options.Accent(), SetCustom, function()
			db.accentCustom = code
			SetAccent(choice)
		end)
	end,
		"Opens the colour picker (you can also paste a colour code there). The colour you pick becomes the Custom accent. Only for the Hypermodern style.")
	-- Greyed out unless Style is Hypermodern.
	local function IsHypermodern() return db.style == "hypermodern" end
	for _, row in ipairs({ accentRow, pickRow }) do
		if row and row.AddModifyPredicate then row:AddModifyPredicate(IsHypermodern) end
	end

	-- Debug: for checking the addon, out of the way of normal use.
	local debug = Child("Debug")
	Checkbox(debug, "QuickFoodBar_DebugEffectTexts", "debugEffectTexts", "Debug: sample effect texts",
		"On: the list shows sample items with known effect texts (one plain, then the hard wordings and two half-loaded ones) instead of your bags, to check how the effect text is read. Clicking a row still uses that item if it is in your bags. Turn off for normal use.")
	debug.layout:AddInitializer(CreateSettingsButtonInitializer("First-use window", "Reset first time window",
		function()
			local ok, reason = ns.Setup.Reset()
			if not ok then
				print(ns.TITLE .. ": cannot reset (" .. reason .. ").")
				return
			end
			ns.Options.Reset(db)
			-- Also through the settings, so the Settings system saves the defaults before the reload.
			for _, s in ipairs(settings) do
				if s.setting.SetValue then s.setting:SetValue(db[s.key]) end
			end
			-- Reload, so the addon starts as on a fresh install (the first-use window shows again).
			if ReloadUI then ReloadUI() end
		end, "Back to a fresh install: removes your key and action bar macro for this addon, puts every setting back to its default (also the Edit Mode position) and undoes \"Don't show this again\". Then reloads the UI.", false))
end

-- The game's colour picker, starting at `color` ({ r, g, b }). onPick(color) runs as the colour
-- changes; onCancel when the player cancels.
function SettingsPanel.PickColor(color, onPick, onCancel)
	local picker = ColorPickerFrame
	if not picker then return end
	local function Picked() onPick({ picker:GetColorRGB() }) end
	local function Cancel() onCancel() end
	if picker.SetupColorPickerAndShow then
		picker:SetupColorPickerAndShow({ r = color[1], g = color[2], b = color[3], hasOpacity = false,
			swatchFunc = Picked, cancelFunc = Cancel })
	else
		picker.func, picker.cancelFunc, picker.hasOpacity = Picked, Cancel, false
		picker.previousValues = { color[1], color[2], color[3] }
		picker:SetColorRGB(color[1], color[2], color[3])
		picker:Hide()
		picker:Show()
	end
end

-- Open this addon's page in Options > AddOns.
function SettingsPanel.Open()
	if SettingsPanel.category then Settings.OpenToCategory(SettingsPanel.category:GetID()) end
end
