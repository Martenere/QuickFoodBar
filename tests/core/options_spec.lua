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
		assert.same(Options.DEFAULTS, Options.Init(nil))
		assert.truthy(Options.Init(nil) ~= Options.DEFAULTS, "the saved table must be a copy, not the defaults")
	end)

	it("puts a choice option with a value it no longer allows back to its default", function()
		local db = Options.Init({ openAt = "center", keyMode = "press" })
		assert.equals("mouse", db.openAt)
		assert.equals("press", db.keyMode)
	end)

	it("keeps saved values", function()
		Options.Init({ fullEffectText = true })
		assert.is_true(Options.Get("fullEffectText"))
	end)
end)
