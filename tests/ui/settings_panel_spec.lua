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
	}
	CreateSettingsButtonInitializer = function(label, text, onClick)
		return { kind = "button", label = label, text = text, onClick = onClick }
	end
	CreateKeybindingEntryInitializer = function() error("taints Blizzard's settings") end
	BINDING_NAME_CONSUMABLEWHEEL_OPEN = "Show wheel (hold)"
	return panel
end

local function Uninstall()
	Settings, CreateSettingsButtonInitializer, CreateKeybindingEntryInitializer = nil, nil, nil
	BINDING_NAME_CONSUMABLEWHEEL_OPEN = nil
end

describe("SettingsPanel.Register", function()
	local SettingsPanel = Addon.Load({ "ui/SettingsPanel.lua" }).SettingsPanel

	it("registers the panel under the addon name", function()
		local panel = InstallSettings()
		SettingsPanel.Register()
		assert.equals("ConsumableWheel", panel.name)
		assert.is_true(panel.registered)
		Uninstall()
	end)

	it("adds a button that opens Keybindings, never Blizzard's key row", function()
		local panel = InstallSettings()
		SettingsPanel.Register()
		assert.equals("Show wheel (hold)", panel.rows[1].label)
		panel.rows[1].onClick()
		assert.equals(42, panel.opened)
		Uninstall()
	end)
end)
