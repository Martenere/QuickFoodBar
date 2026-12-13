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
		assert.same({ debugEffectTexts = false, fullEffectText = false, keyMode = "hold", openAt = "mouse", openX = 0, openY = 0, selectMode = "free", slideStep = 32, style = "neutral" }, Options.Init(nil))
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
