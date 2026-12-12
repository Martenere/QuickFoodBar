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
	CreateSettingsButtonInitializer = function(label, text, onClick)
		return { kind = "button", label = label, text = text, onClick = onClick }
	end
	CreateKeybindingEntryInitializer = function() error("taints Blizzard's settings") end
	BINDING_NAME_CONSUMABLEWHEEL_OPEN = "Show consumables (hold)"
	MinimalSliderWithSteppersMixin = { Label = { Right = "Right" } }
	return panel
end

local function Uninstall()
	Settings, CreateSettingsButtonInitializer, CreateKeybindingEntryInitializer = nil, nil, nil
	BINDING_NAME_CONSUMABLEWHEEL_OPEN, MinimalSliderWithSteppersMixin = nil, nil
end

describe("SettingsPanel.Register", function()
	local SettingsPanel = Addon.Load({ "core/Options.lua", "ui/SettingsPanel.lua" }).SettingsPanel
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
		local setting = panel.rows[1].setting
		assert.equals("checkbox", panel.rows[1].kind)
		assert.equals("fullEffectText", setting.key)
		assert.equals(db, setting.tbl)
		assert.equals("Boolean", setting.varType)
		assert.is_false(setting.default)
		Uninstall()
	end)

	it("adds a button that opens Keybindings, never Blizzard's key row", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		assert.equals("Show consumables (hold)", panel.rows[2].label)
		panel.rows[2].onClick()
		assert.equals(42, panel.opened)
		Uninstall()
	end)

	it("adds a Selection dropdown: Free cursor or Slide select, Free cursor by default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = panel.rows[3]
		assert.equals("dropdown", row.kind)
		assert.equals("selectMode", row.setting.key)
		assert.equals("String", row.setting.varType)
		assert.equals("free", row.setting.default)
		assert.same({ { value = "free", label = "Free cursor" }, { value = "slide", label = "Slide select" } }, row.options())
		Uninstall()
	end)

	it("adds a Slide distance slider, 32 px by default", function()
		local panel = InstallSettings()
		SettingsPanel.Register(db)
		local row = panel.rows[4]
		assert.equals("slider", row.kind)
		assert.equals("slideStep", row.setting.key)
		assert.equals("Number", row.setting.varType)
		assert.equals(32, row.setting.default)
		assert.equals(10, row.options.min)
		assert.equals(80, row.options.max)
		assert.equals("40 px", row.options.format(40))
		Uninstall()
	end)

	it("enables Slide distance only while Selection is Slide select", function()
		local panel = InstallSettings()
		local saved = { fullEffectText = false, selectMode = "free", slideStep = 32 }
		SettingsPanel.Register(saved)
		local slider = panel.rows[4]
		assert.is_true(slider.parent == panel.rows[3])
		assert.is_false(slider.enabled())
		saved.selectMode = "slide"
		assert.is_true(slider.enabled())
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
