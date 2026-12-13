local Addon = require("tests.helpers.addon")

-- Fake Settings API: records the rows added to the panel.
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
		CreateSlider = function(_, setting, options)
			local row = { kind = "slider", setting = setting, options = options }
			function row:SetParentInitializer(parent, enabled) self.parent, self.enabled = parent, enabled end
			table.insert(panel.rows, row)
			return row
		end,
		RegisterAddOnSetting = function(_, variable, key, tbl, varType, label, default)
			return { variable = variable, key = key, tbl = tbl, varType = varType, label = label, default = default }
		end,
		CreateCheckbox = function(_, setting) table.insert(panel.rows, { kind = "checkbox", setting = setting }) end,
		CreateDropdown = function(_, setting, options)
			local row = { kind = "dropdown", setting = setting, options = options }
			table.insert(panel.rows, row)
			return row
		end,
		CreateControlTextContainer = function()
			local data = {}
			return { Add = function(_, value, label) table.insert(data, { value = value, label = label }) end, GetData = function() return data end }
		end,
	}
	CreateSettingsButtonInitializer = function(label, text, onClick, tooltip)
		return { kind = "button", label = label, text = text, onClick = onClick, tooltip = tooltip }
	end
	CreateSettingsListSectionHeaderInitializer = function(name, tooltip)
		return { kind = "header", name = name, tooltip = tooltip }
	end
	CreateKeybindingEntryInitializer = function() error("taints Blizzard's settings") end
	BINDING_NAME_CONSUMABLEWHEEL_OPEN = "Show consumables"
	MinimalSliderWithSteppersMixin = { Label = { Right = "Right" } }
	return panel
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

local function Uninstall()
	Settings, CreateSettingsButtonInitializer, CreateKeybindingEntryInitializer = nil, nil, nil
	CreateSettingsListSectionHeaderInitializer = nil
	BINDING_NAME_CONSUMABLEWHEEL_OPEN, MinimalSliderWithSteppersMixin = nil, nil
end

describe("SettingsPanel.Register", function()
	local ns = Addon.Load({ "core/Options.lua", "ui/SettingsPanel.lua" })
	local SettingsPanel = ns.SettingsPanel
	local db = { fullEffectText = false, selectMode = "free", slideStep = 32 }

	it("registers the panel under the addon name", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		assert.equals("ConsumableWheel", panel.name)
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

	it("adds a Key behaviour dropdown under the keybind button: Hold or Press once, Hold by default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = RowFor(panel, "keyMode")
		local button = ButtonRow(panel, "Set keybind")
		for i, r in ipairs(panel.rows) do
			if r == button then assert.is_true(panel.rows[i + 1] == row) end
		end
		assert.equals("dropdown", row.kind)
		assert.equals("hold", row.setting.default)
		assert.same({ { value = "hold", label = "Hold" }, { value = "press", label = "Press once" } }, row.options())
		Uninstall()
	end)

	it("adds a Where to open menu? dropdown: Mouse or Fixed position, Mouse by default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = RowFor(panel, "openAt")
		assert.equals("Where to open menu?", row.setting.label)
		assert.equals("mouse", row.setting.default)
		assert.same({ { value = "mouse", label = "Mouse" }, { value = "fixed", label = "Fixed position" } }, row.options())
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

	it("groups the settings: Open the list, Pick an item, Look", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local order = {}
		for _, row in ipairs(panel.rows) do
			order[#order + 1] = row.kind == "header" and ("# " .. row.name) or (row.setting and row.setting.key or row.text)
		end
		assert.same({ "# Open the list", "Show", "Set keybind", "keyMode", "Put on action bar", "openAt",
			"# Pick an item", "selectMode", "slideStep",
			"# Look", "style", "fullEffectText", "dimWhenFull",
			"# Debug", "debugEffectTexts", "Reset first time window" }, order)
		Uninstall()
	end)

	it("puts Debug on its own sub-page when the client has sub-pages", function()
		local panel = InstallSettings()
		local sub = { rows = {} }
		Settings.RegisterVerticalLayoutSubcategory = function(parent, name)
			sub.parent, sub.name = parent, name
			return sub, { AddInitializer = function(_, row) table.insert(sub.rows, row) end }
		end
		local createCheckbox = Settings.CreateCheckbox
		Settings.CreateCheckbox = function(target, setting)
			table.insert(target == sub and sub.rows or panel.rows, { kind = "checkbox", setting = setting })
		end
		SettingsPanel.Register(db)
		assert.equals("Debug", sub.name)
		assert.is_true(sub.parent == panel)
		assert.equals("debugEffectTexts", sub.rows[1].setting.key)
		assert.equals("Reset first time window", sub.rows[2].text)
		assert.is_nil(RowFor(panel, "debugEffectTexts"))
		Settings.CreateCheckbox = createCheckbox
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
