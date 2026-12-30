local Addon = require("tests.helpers.addon")

describe("Options", function()
	local Options

	before_each(function()
		Options = Addon.Load({ "Options" }).Options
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

	it("resets the same saved table to a fresh install, dropping values it no longer knows", function()
		local db = Options.Init({ fullEffectText = not Options.DEFAULTS.fullEffectText, welcomeDismissed = true, oldKey = 1 })
		assert.is_true(Options.Reset(db) == db)
		assert.same(Options.DEFAULTS, db)
	end)

	it("reads colour codes with or without #, in any case, and refuses anything else", function()
		assert.same({ 1, 0, 0 }, Options.ParseHex("#FF0000"))
		assert.same({ 0, 0, 1 }, Options.ParseHex(" 0000ff "))
		for _, bad in ipairs({ "", "#FFF", "12345G", "#1234567", "red" }) do assert.is_nil(Options.ParseHex(bad)) end
		assert.is_nil(Options.ParseHex(nil))
		for _, color in pairs(Options.ACCENTS) do
			assert.equals(Options.Hex(color), Options.Hex(Options.ParseHex(Options.Hex(color))))
		end
	end)

	it("gives each preset accent, a custom one, and the default for a custom code that does not parse", function()
		for name, color in pairs(Options.ACCENTS) do
			Options.Init({ accentColor = name })
			assert.same(color, Options.Accent())
		end
		Options.Init({ accentColor = "custom", accentCustom = "FF0000" })
		assert.same({ 1, 0, 0 }, Options.Accent())
		Options.Init({ accentColor = "custom", accentCustom = "nope" })
		assert.same(Options.ACCENTS[Options.DEFAULTS.accentColor], Options.Accent())
	end)

	it("has a preset default accent and a valid default code", function()
		assert.truthy(Options.ACCENTS[Options.DEFAULTS.accentColor])
		assert.truthy(Options.ParseHex(Options.DEFAULTS.accentCustom))
	end)

	it("has a default that is one of the choices, for every choice option", function()
		for key, choices in pairs(Options.CHOICES) do
			assert.is_true(choices[Options.DEFAULTS[key]], key)
		end
	end)
end)
