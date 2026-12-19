-- Language packs, through EffectParser: which pack parses, when it is built, and that a pack only
-- needs words and sentences (the kinds are shared). The made-up language "xxXX" stands in for a real
-- one, so these tests do not pin any real language's wording.
local Addon = require("tests.helpers.addon")

describe("effect language packs", function()
	local ns

	before_each(function()
		ns = Addon.Load({ "core/EffectLex.lua", "core/EffectRules.lua", "core/EffectParser.lua" })
	end)

	local REFERENCE_TEXT = "Restores 72 health over 18 sec.  Must remain seated while eating."
	local TEXT = "Rest 1.125,5 hp in 30 sek. Sit while munching."

	-- A pack built from the reference language's words, with another number format and its own words.
	local builds
	local function RegisterMadeUp(locale)
		builds = 0
		ns.EffectLanguages.Register(locale or "xxXX", function()
			builds = builds + 1
			local pack = ns.EffectLanguages.builders[ns.EffectLanguages.DEFAULT]()
			local words = pack.words
			words.thousands, words.decimal = ".", ","
			words.resources = { hp = "health", mp = "mana" }
			words.seconds = { sek = 1 }
			words.seated = { munching = "eating" }
			pack.sentences = {
				{ name = "restoreOver", kind = "restoreOver", keys = { "rest" }, pattern = "^Rest (.+) in ({NUM}) (%a+)$" },
				{ name = "seated", kind = "seated", keys = { "sit" }, needs = "restore", pattern = "^Sit while (%a+)$" },
			}
			return pack
		end)
	end

	it("reads a client language without a pack like the reference language", function()
		local reference = ns.EffectParser.Parse(REFERENCE_TEXT)
		ns.EffectParser.SetLocale("noPack")
		assert.equals(ns.EffectLanguages.DEFAULT, ns.EffectParser.Locale())
		local effect = ns.EffectParser.Parse(REFERENCE_TEXT)
		assert.same(reference.restores, effect.restores)
		assert.equals(reference.seated, effect.seated)
	end)

	it("parses with the client language's pack: its number format, words and sentences, the shared kinds", function()
		RegisterMadeUp()
		ns.EffectParser.SetLocale("xxXX")
		assert.equals("xxXX", ns.EffectParser.Locale())
		local effect = ns.EffectParser.Parse(TEXT)
		assert.same({ { resource = "health", amount = 1125.5, timing = "over", seconds = 30 } }, effect.restores)
		assert.equals("eating", effect.seated)
		assert.is_nil(effect.partial)
	end)

	it("builds a pack only when its language is used, and only once", function()
		RegisterMadeUp()
		ns.EffectParser.Parse(REFERENCE_TEXT)
		assert.equals(0, builds)
		ns.EffectParser.SetLocale("xxXX")
		ns.EffectParser.Parse(TEXT)
		ns.EffectParser.Parse("Rest 5 mp in 10 sek.")
		assert.equals(1, builds)
	end)

	it("parses a text again after the language changes", function()
		RegisterMadeUp()
		assert.equals(0, #ns.EffectParser.Parse(TEXT).restores)
		ns.EffectParser.SetLocale("xxXX")
		assert.equals(1, #ns.EffectParser.Parse(TEXT).restores)
	end)

	it("every pack: each sentence has a known kind, a name, an anchored pattern and lower-case keys", function()
		RegisterMadeUp()
		for locale in pairs(ns.EffectLanguages.builders) do
			for _, rule in ipairs(ns.EffectRules.For(locale).list) do
				local where = locale .. " " .. tostring(rule.name)
				assert.truthy(rule.name, locale .. ": sentence without name")
				assert.truthy(ns.EffectRules.kinds[rule.kind], where .. ": unknown kind")
				assert.truthy(rule.pattern:sub(1, 1) == "^" and rule.pattern:sub(-1) == "$", where .. " is not anchored")
				for _, key in ipairs(rule.keys or {}) do assert.equals(key:lower(), key) end
			end
		end
	end)
end)
