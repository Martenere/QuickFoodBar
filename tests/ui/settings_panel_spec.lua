local Addon = require("tests.helpers.addon")

-- Fake Settings API: records the rows added to the panel. Without RegisterVerticalLayoutSubcategory
-- (an older client) every page lands on the main panel; WithPages adds sub-pages.
local function InstallSettings()
	local panel = { rows = {}, registered = false }
	Settings = {
		KEYBINDINGS_CATEGORY_ID = 42,
		RegisterVerticalLayoutCategory = function(name)
			panel.name = name
			panel.GetID = function() return 7 end
			return panel, { AddInitializer = function(_, row) table.insert(panel.rows, row) end }
		end,
		RegisterAddOnCategory = function(category) category.registered = true end,
		OpenToCategory = function(id) panel.opened = id end,
		VarType = { Boolean = "Boolean", String = "String", Number = "Number" },
		CreateSliderOptions = function(min, max, step)
			return { min = min, max = max, step = step, SetLabelFormatter = function(o, _, fn) o.format = fn end }
		end,
		CreateSlider = function(category, setting, options)
			local row = { kind = "slider", setting = setting, options = options }
			function row:SetParentInitializer(parent, enabled) self.parent, self.enabled = parent, enabled end
			table.insert(category.rows, row)
			return row
		end,
		RegisterAddOnSetting = function(_, variable, key, tbl, varType, label, default)
			return { variable = variable, key = key, tbl = tbl, varType = varType, label = label, default = default }
		end,
		CreateCheckbox = function(category, setting) table.insert(category.rows, { kind = "checkbox", setting = setting }) end,
		CreateDropdown = function(category, setting, options)
			local row = { kind = "dropdown", setting = setting, options = options,
				AddModifyPredicate = function(self, fn) self.enabled = fn end }
			table.insert(category.rows, row)
			return row
		end,
		CreateControlTextContainer = function()
			local data = {}
			return { Add = function(_, value, label) table.insert(data, { value = value, label = label }) end, GetData = function() return data end }
		end,
	}
	CreateSettingsButtonInitializer = function(label, text, onClick, tooltip)
		return { kind = "button", label = label, text = text, onClick = onClick, tooltip = tooltip,
			AddModifyPredicate = function(self, fn) self.enabled = fn end }
	end
	CreateSettingsListSectionHeaderInitializer = function(name, tooltip)
		return { kind = "header", name = name, tooltip = tooltip }
	end
	CreateKeybindingEntryInitializer = function() error("taints Blizzard's settings") end
	BINDING_NAME_QUICKFOODBAR_OPEN = "Show consumables"
	MinimalSliderWithSteppersMixin = { Label = { Right = "Right" } }
	return panel
end

-- Give the fake client sub-pages; returns them by name as they are made.
local function WithPages()
	local pages = {}
	Settings.RegisterVerticalLayoutSubcategory = function(parent, name)
		local page = { rows = {}, parent = parent, name = name }
		pages[name] = page
		return page, { AddInitializer = function(_, row) table.insert(page.rows, row) end }
	end
	return pages
end

-- Make the fake client's checkboxes return their row, which records its parent row as the slider does.
local function WithCheckboxRows()
	Settings.CreateCheckbox = function(category, setting)
		local row = { kind = "checkbox", setting = setting }
		function row:SetParentInitializer(parent, enabled) self.parent, self.enabled = parent, enabled end
		table.insert(category.rows, row)
		return row
	end
end

-- `# heading` or the setting key / button text of each row.
local function Order(rows)
	local order = {}
	for _, row in ipairs(rows) do
		order[#order + 1] = row.kind == "header" and ("# " .. row.name) or (row.setting and row.setting.key or row.text)
	end
	return order
end

-- The first row of `kind`, in panel order.
local function Row(panel, kind)
	for _, row in ipairs(panel.rows) do
		if row.kind == kind then return row end
	end
end

-- The button row whose button reads `text`.
local function ButtonRow(panel, text)
	for _, row in ipairs(panel.rows) do
		if row.kind == "button" and row.text == text then return row end
	end
end

-- The row bound to saved option `key`.
local function RowFor(panel, key)
	for _, row in ipairs(panel.rows) do
		if row.setting and row.setting.key == key then return row end
	end
end

-- The heading above the row of `key` (a setting key or a button's text) on `page`: "" above the
-- first heading, nil when the page has no such row.
local function HeadingOf(page, key)
	local heading = ""
	for _, row in ipairs(page.rows) do
		if row.kind == "header" then
			heading = row.name
		elseif (row.setting and row.setting.key or row.text) == key then
			return heading
		end
	end
end

local function Uninstall()
	Settings, CreateSettingsButtonInitializer, CreateKeybindingEntryInitializer = nil, nil, nil
	CreateSettingsListSectionHeaderInitializer = nil
	BINDING_NAME_QUICKFOODBAR_OPEN, MinimalSliderWithSteppersMixin = nil, nil
end

describe("SettingsPanel.Register", function()
	local ns = Addon.Load({ "AddOn", "Options", "SettingsPanel" })
	local SettingsPanel = ns.SettingsPanel
	local db = { fullEffectText = false, selectMode = "free", slideStep = 32 }

	it("registers the panel under the addon name", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		assert.equals(ns.TITLE, panel.name)
		assert.is_true(panel.registered)
		Uninstall()
	end)

	it("adds a full effect text checkbox bound to the saved options", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local setting = RowFor(panel, "fullEffectText").setting
		assert.equals("checkbox", RowFor(panel, "fullEffectText").kind)
		assert.equals(db, setting.tbl)
		assert.equals("Boolean", setting.varType)
		assert.is_false(setting.default)
		Uninstall()
	end)

	it("adds a Show instantly checkbox bound to the saved options", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = RowFor(panel, "instant")
		assert.equals("checkbox", row.kind)
		assert.equals(db, row.setting.tbl)
		assert.equals("Boolean", row.setting.varType)
		assert.equals(ns.Options.DEFAULTS.instant, row.setting.default)
		Uninstall()
	end)

	it("adds a Show buff items checkbox bound to the saved options, on its own page", function()
		local panel = InstallSettings()
		local pages = WithPages()
		SettingsPanel.Register(db)
		local page
		for _, candidate in pairs(pages) do
			if RowFor(candidate, "buffItems") then page = candidate end
		end
		local row = RowFor(page, "buffItems")
		assert.equals("checkbox", row.kind)
		assert.equals(db, row.setting.tbl)
		assert.equals("Boolean", row.setting.varType)
		assert.equals(ns.Options.DEFAULTS.buffItems, row.setting.default)
		assert.equals(SettingsPanel.BUFF_ITEMS.label, row.setting.label)
		assert.is_true(page.parent == panel)
		Uninstall()
	end)

	it("adds a debug checkbox for the sample effect texts, off by default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = RowFor(panel, "debugEffectTexts")
		assert.equals("checkbox", row.kind)
		assert.equals("Boolean", row.setting.varType)
		assert.is_false(row.setting.default)
		Uninstall()
	end)

	it("adds a button that opens Keybindings, never Blizzard's key row", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		assert.equals("Show consumables", ButtonRow(panel, "Set keybind").label)
		ButtonRow(panel, "Set keybind").onClick()
		assert.equals(42, panel.opened)
		Uninstall()
	end)

	it("adds a Selection dropdown: Free cursor or Slide select, Free cursor by default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = RowFor(panel, "selectMode")
		assert.equals("dropdown", row.kind)
		assert.equals("selectMode", row.setting.key)
		assert.equals("String", row.setting.varType)
		assert.equals("free", row.setting.default)
		assert.same({ { value = "free", label = "Free cursor" }, { value = "slide", label = "Slide select" } }, row.options())
		Uninstall()
	end)

	it("adds a Slide distance slider in px whose range holds its default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = RowFor(panel, "slideStep")
		assert.equals("slider", row.kind)
		assert.equals("Number", row.setting.varType)
		local default = ns.Options.DEFAULTS.slideStep
		assert.equals(default, row.setting.default)
		assert.truthy(row.options.min <= default and default <= row.options.max)
		assert.truthy(row.options.format(default):find(default .. " px", 1, true))
		Uninstall()
	end)

	it("adds a Key behaviour dropdown: Hold or Press once, Hold by default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = RowFor(panel, "keyMode")
		assert.equals("dropdown", row.kind)
		assert.equals("hold", row.setting.default)
		assert.same({ { value = "hold", label = "Hold" }, { value = "press", label = "Press once" } }, row.options())
		Uninstall()
	end)

	it("adds a List position on screen dropdown: Follow the mouse or Fixed spot, Follow the mouse by default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = RowFor(panel, "openAt")
		assert.equals("List position on screen", row.setting.label)
		assert.equals("mouse", row.setting.default)
		assert.same({ { value = "mouse", label = "Follow the mouse" }, { value = "fixed", label = "Fixed spot" } }, row.options())
		Uninstall()
	end)

	it("adds a Style dropdown: Blizzlike, Neutral or Hypermodern, Neutral by default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = RowFor(panel, "style")
		assert.equals("neutral", row.setting.default)
		assert.same({ { value = "blizzlike", label = "Blizzlike" }, { value = "neutral", label = "Neutral" },
			{ value = "hypermodern", label = "Hypermodern" } }, row.options())
		Uninstall()
	end)

	it("adds a button that puts the action bar macro on the cursor", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local button
		for _, row in ipairs(panel.rows) do
			if row.kind == "button" and row.text == "Put on action bar" then button = row end
		end
		assert.truthy(button)
		local picked, said = false, nil
		ns.ActionBar = { PickUpMacro = function() picked = true; return true end }
		local realPrint = print
		print = function(text) said = text end
		button.onClick()
		print = realPrint
		assert.is_true(picked)
		assert.truthy(said:find("action bar slot", 1, true))
		Uninstall()
	end)

	it("adds a Grey out wasted food and drink checkbox, on by default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = RowFor(panel, "dimWhenFull")
		assert.equals("checkbox", row.kind)
		assert.is_true(row.setting.default)
		Uninstall()
	end)

	it("has a debug button that resets to a fresh install: no key, no macro, window not turned off", function()
		local panel = InstallSettings()
		local saved = { welcomeDismissed = true }
		local reset = 0
		SettingsPanel.Register(saved)
		ns.Setup = { Reset = function() reset = reset + 1; return true end }
		local realPrint = print
		print = function() end
		ButtonRow(panel, "Reset first time window").onClick()
		print = realPrint
		assert.equals(1, reset)
		assert.is_false(saved.welcomeDismissed)
		Uninstall()
	end)

	it("puts every setting back to its default when reset, then reloads the UI", function()
		local panel = InstallSettings()
		local reloads = 0
		ReloadUI = function() reloads = reloads + 1 end
		local saved = ns.Options.Init({ slideStep = ns.Options.DEFAULTS.slideStep + 2, openX = 40, welcomeDismissed = true })
		SettingsPanel.Register(saved)
		local slider = RowFor(panel, "slideStep").setting
		function slider:SetValue(value) self.shown = value end
		ns.Setup = { Reset = function() return true end }
		local realPrint = print
		print = function() end
		ButtonRow(panel, "Reset first time window").onClick()
		print = realPrint
		assert.same(ns.Options.DEFAULTS, saved)
		assert.equals(ns.Options.DEFAULTS.slideStep, slider.shown)
		assert.equals(1, reloads)
		ReloadUI = nil
		Uninstall()
	end)

	it("sets a custom accent from the colour picker, and Cancel puts the old choice back", function()
		local panel = InstallSettings()
		local saved = ns.Options.Init({})
		local before = { saved.accentColor, saved.accentCustom }
		SettingsPanel.Register(saved)
		local picked
		ColorPickerFrame = {
			SetupColorPickerAndShow = function(_, info) picked = info end,
			GetColorRGB = function() return 1, 0, 0 end,
		}
		ButtonRow(panel, "Pick colour").onClick()
		picked.swatchFunc()
		assert.equals("custom", saved.accentColor)
		assert.same({ 1, 0, 0 }, ns.Options.ParseHex(saved.accentCustom))
		picked.cancelFunc()
		assert.same(before, { saved.accentColor, saved.accentCustom })
		ColorPickerFrame = nil
		Uninstall()
	end)

	it("enables the accent colour rows only while Style is Hypermodern", function()
		local panel = InstallSettings()
		local saved = ns.Options.Init({})
		SettingsPanel.Register(saved)
		local rows = { RowFor(panel, "accentColor"), ButtonRow(panel, "Pick colour") }
		for _, style in ipairs(SettingsPanel.STYLES) do
			saved.style = style.value
			for _, row in ipairs(rows) do assert.equals(style.value == "hypermodern", row.enabled()) end
		end
		Uninstall()
	end)

	it("enables the Blizzlike look only while Style is Blizzlike, with every variant to choose", function()
		local panel = InstallSettings()
		local saved = ns.Options.Init({})
		SettingsPanel.Register(saved)
		local row = RowFor(panel, "blizzlikeVariant")
		for _, style in ipairs(SettingsPanel.STYLES) do
			saved.style = style.value
			assert.equals(style.value == "blizzlike", row.enabled())
		end
		local listed = {}
		for _, v in ipairs(SettingsPanel.BLIZZLIKE_VARIANTS) do listed[v.value] = true end
		assert.same(ns.Options.CHOICES.blizzlikeVariant, listed)
		Uninstall()
	end)

	it("enables Slide distance only while Selection is Slide select", function()
		local panel = InstallSettings()
		local saved = { fullEffectText = false, selectMode = "free", slideStep = 32 }
		SettingsPanel.Register(saved)
		local slider = Row(panel, "slider")
		assert.is_true(slider.parent == RowFor(panel, "selectMode"))
		assert.is_false(slider.enabled())
		saved.selectMode = "slide"
		assert.is_true(slider.enabled())
		Uninstall()
	end)

	it("starts with Open the list and a Quick overview button that toggles the help window", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		assert.equals("header", panel.rows[1].kind)
		assert.equals("Open the list", panel.rows[1].name)
		assert.is_nil(panel.rows[1].tooltip) -- the help is behind the button now
		local quick = panel.rows[2]
		assert.equals("Quick overview", quick.label)
		local shown
		ns.HelpBox = { Toggle = function(lines) shown = lines end }
		quick.onClick()
		assert.is_true(shown == SettingsPanel.HOW_TO)
		local text = table.concat(shown, " ")
		assert.truthy(text:find("mouse wheel", 1, true))
		assert.truthy(text:find("1-9", 1, true))
		Uninstall()
	end)

	it("keeps only the essentials on the main page, with Advanced, Style and Debug as its children", function()
		local panel = InstallSettings()
		local pages = WithPages()
		SettingsPanel.Register(db)
		-- Per page: the rows (setting key or button text) under each heading; "" is above the first.
		local where = {
			[panel] = { ["Open the list"] = { "Set keybind", "keyMode", "Put on action bar" }, Look = { "style" },
				Items = { "buffItems" } },
			[pages.Advanced] = { ["Open the list"] = { "openAt", "buttonByBar", "instant" },
				["Pick an item"] = { "selectMode", "slideStep" }, Text = { "fullEffectText", "dimWhenFull" } },
			[pages.Style] = { Blizzlike = { "blizzlikeVariant" }, Hypermodern = { "accentColor", "Pick colour" } },
			[pages.Debug] = { [""] = { "debugEffectTexts", "Reset first time window" } },
		}
		for page, headings in pairs(where) do
			assert.is_true(page == panel or page.parent == panel, page.name)
			for heading, keys in pairs(headings) do
				for _, key in ipairs(keys) do
					assert.equals(heading, HeadingOf(page, key), key)
					if page ~= panel then assert.is_nil(HeadingOf(panel, key), key .. " is on the main page too") end
				end
			end
		end
		Uninstall()
	end)

	it("adds an After using an item dropdown on the Advanced page, with every choice of the option", function()
		InstallSettings()
		local pages = WithPages()
		SettingsPanel.Register(db)
		local row = RowFor(pages.Advanced, "afterUse")
		assert.equals("dropdown", row.kind)
		assert.equals(ns.Options.DEFAULTS.afterUse, row.setting.default)
		local offered = {}
		for _, option in ipairs(row.options()) do
			offered[option.value] = true
			assert.equals("string", type(option.label))
		end
		assert.same(ns.Options.CHOICES.afterUse, offered)
		Uninstall()
	end)

	it("puts the children under headings on the main page when the client has no sub-pages", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local order = table.concat(Order(panel.rows), ",")
		assert.truthy(order:find("# Advanced,# Open the list,openAt", 1, true))
		assert.truthy(order:find("# Debug,debugEffectTexts,Reset first time window", 1, true))
		Uninstall()
	end)

	it("opens its own page", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		SettingsPanel.Open()
		assert.equals(7, panel.opened)
		Uninstall()
	end)
end)

describe("SettingsPanel.Register and the kinds of buff items", function()
	local Buffs = require("tests.helpers.buffs")
	local ns = Addon.Load({ "AddOn", "Options", "BuffItems", "Categories", "SettingsPanel" })
	local SettingsPanel = ns.SettingsPanel
	local panel, page, saved

	before_each(function()
		panel = InstallSettings()
		local pages = WithPages()
		WithCheckboxRows()
		saved = ns.Options.Init({})
		SettingsPanel.Register(saved)
		for _, candidate in pairs(pages) do
			if RowFor(candidate, "buffItems") then page = candidate end
		end
	end)

	after_each(function() Uninstall() end)

	it("adds a checkbox for each buff category's option, bound to the saved options, beside Show buff items", function()
		for _, category in ipairs(Buffs.Categories(ns)) do
			local row = RowFor(page, category.option)
			assert.truthy(row, category.key)
			assert.equals("checkbox", row.kind)
			assert.equals(saved, row.setting.tbl)
			assert.equals("Boolean", row.setting.varType)
			assert.equals(ns.Options.DEFAULTS[category.option], row.setting.default)
			assert.equals("string", type(row.setting.label))
		end
	end)

	it("puts each under that page's Show buff items row, enabled only while it is on", function()
		for _, category in ipairs(Buffs.Categories(ns)) do
			local row = RowFor(page, category.option)
			assert.is_true(row.parent == RowFor(page, "buffItems"), category.key)
			saved.buffItems = true
			assert.is_true(row.enabled())
			saved.buffItems = false
			assert.is_false(row.enabled())
		end
	end)

	it("keeps them off the main page", function()
		for _, category in ipairs(Buffs.Categories(ns)) do
			assert.is_nil(RowFor(panel, category.option), category.key)
		end
	end)

	it("has no kind that is not a buff category's option", function()
		local options = {}
		for _, category in ipairs(Buffs.Categories(ns)) do options[category.option] = true end
		for _, kind in ipairs(SettingsPanel.BUFF_KINDS) do
			assert.is_true(options[kind.key], kind.key)
		end
	end)
end)
