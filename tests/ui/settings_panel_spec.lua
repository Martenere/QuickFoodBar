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
	GetNumBindings = function() return 2 end
	GetBinding = function(i) return ({ "OTHER", "CONSUMABLEWHEEL_OPEN" })[i] end
	BINDING_NAME_CONSUMABLEWHEEL_OPEN = "Show wheel (hold)"
	return panel
end

local function Uninstall()
	Settings, CreateSettingsButtonInitializer, CreateKeybindingEntryInitializer = nil, nil, nil
	GetNumBindings, GetBinding, C_KeyBindings, BINDING_NAME_CONSUMABLEWHEEL_OPEN = nil, nil, nil, nil
end

describe("SettingsPanel.Register", function()
	local SettingsPanel = Addon.Load({ "ui/SettingsPanel.lua" }).SettingsPanel

	it("adds a keybind row for the wheel binding when the client supports it", function()
		local panel = InstallSettings()
		CreateKeybindingEntryInitializer = function(index) return { kind = "keybind", index = index } end

		assert.equals("keybind", SettingsPanel.Register())
		assert.same({ { kind = "keybind", index = 2 } }, panel.rows)
		assert.equals("ConsumableWheel", panel.name)
		assert.is_true(panel.registered)
		Uninstall()
	end)

	it("falls back to a button that opens Keybindings", function()
		local panel = InstallSettings()

		assert.equals("button", SettingsPanel.Register())
		assert.equals("Show wheel (hold)", panel.rows[1].label)
		panel.rows[1].onClick()
		assert.equals(42, panel.opened)
		Uninstall()
	end)
end)
