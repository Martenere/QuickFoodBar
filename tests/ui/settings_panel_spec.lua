local Addon = require("tests.helpers.addon")

-- Fake Settings API: records the rows added to the panel.
local function InstallSettings()
	local panel = { rows = {}, registered = false }
	Settings = {
		KEYBINDINGS_CATEGORY_ID = 42,
		RegisterVerticalLayoutCategory = function(name)
			panel.name = name
			return panel, { AddInitializer = function(_, row) table.insert(panel.rows, row) end }
		end,
		RegisterAddOnCategory = function(category) category.registered = true end,
		OpenToCategory = function(id) panel.opened = id end,
		VarType = { Boolean = "Boolean" },
		RegisterAddOnSetting = function(_, variable, key, tbl, varType, label, default)
			return { variable = variable, key = key, tbl = tbl, varType = varType, label = label, default = default }
		end,
		CreateCheckbox = function(_, setting) table.insert(panel.rows, { kind = "checkbox", setting = setting }) end,
	}
	CreateSettingsButtonInitializer = function(label, text, onClick)
		return { kind = "button", label = label, text = text, onClick = onClick }
	end
	CreateKeybindingEntryInitializer = function() error("taints Blizzard's settings") end
	BINDING_NAME_CONSUMABLEWHEEL_OPEN = "Show consumables (hold)"
	return panel
end

local function Uninstall()
	Settings, CreateSettingsButtonInitializer, CreateKeybindingEntryInitializer = nil, nil, nil
	BINDING_NAME_CONSUMABLEWHEEL_OPEN = nil
end

describe("SettingsPanel.Register", function()
	local SettingsPanel = Addon.Load({ "core/Options.lua", "ui/SettingsPanel.lua" }).SettingsPanel
	local db = { fullEffectText = false }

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
end)
