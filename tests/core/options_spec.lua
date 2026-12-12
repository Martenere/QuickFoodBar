local Addon = require("tests.helpers.addon")

describe("Options", function()
	local Options

	before_each(function()
		Options = Addon.Load({ "core/Options.lua" }).Options
	end)

	it("returns defaults before Init", function()
		assert.is_false(Options.Get("fullEffectText"))
	end)

	it("creates a saved table with defaults on first run", function()
		assert.same({ fullEffectText = false, keyMode = "hold", openAt = "mouse", selectMode = "free", slideStep = 32 }, Options.Init(nil))
	end)

	it("keeps saved values", function()
		Options.Init({ fullEffectText = true })
		assert.is_true(Options.Get("fullEffectText"))
	end)
end)
