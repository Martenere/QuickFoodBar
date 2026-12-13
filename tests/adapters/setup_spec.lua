local Addon = require("tests.helpers.addon")

describe("Setup", function()
	local Setup, bound, macros, saved

	before_each(function()
		bound, macros, saved = { F = true, ["SHIFT-F"] = true }, { ConsumableWheel = 121 }, nil
		InCombatLockdown = function() return false end
		GetBindingKey = function()
			local keys = {}
			for key in pairs(bound) do keys[#keys + 1] = key end
			table.sort(keys)
			return unpack(keys)
		end
		SetBinding = function(key, command) bound[key] = command and true or nil end
		SaveBindings = function(set) saved = set end
		GetCurrentBindingSet = function() return 2 end
		GetMacroIndexByName = function(name) return macros[name] or 0 end
		DeleteMacro = function(index)
			for name, i in pairs(macros) do if i == index then macros[name] = nil end end
		end
		local ns = Addon.Load({ "adapters/ActionBar.lua", "adapters/Setup.lua" })
		Setup = ns.Setup
	end)

	after_each(function()
		InCombatLockdown, GetBindingKey, SetBinding, SaveBindings, GetCurrentBindingSet = nil, nil, nil, nil, nil
		GetMacroIndexByName, DeleteMacro = nil, nil
	end)

	it("sees a key or the macro as a way to open", function()
		assert.is_true(Setup.HasWayToOpen())
		bound = {}
		assert.is_true(Setup.HasWayToOpen())
		macros = {}
		assert.is_false(Setup.HasWayToOpen())
	end)

	it("resets to a fresh install: unbinds every key, saves, and deletes the macro", function()
		assert.is_true(Setup.Reset())
		assert.same({}, bound)
		assert.equals(2, saved)
		assert.same({}, macros)
		assert.is_false(Setup.HasWayToOpen())
	end)

	it("does nothing in combat", function()
		InCombatLockdown = function() return true end
		local ok, reason = Setup.Reset()
		assert.is_false(ok)
		assert.truthy(reason:find("combat", 1, true))
		assert.is_true(Setup.HasKey())
	end)
end)
