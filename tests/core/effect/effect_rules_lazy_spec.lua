local Addon = require("tests.helpers.addon")

-- Loading the addon builds no language's rules: a client builds only its own language, on its first
-- parse. Building rules is the costly part of loading the parser.
describe("EffectRules building", function()
	local ns, built

	before_each(function()
		ns = Addon.Load({ "EffectLex", "enUS", "deDE" })
		built = {}
		local builders = ns.EffectLanguages.builders
		for locale, build in pairs(builders) do
			builders[locale] = function(...)
				built[locale] = (built[locale] or 0) + 1
				return build(...)
			end
		end
		-- The rest of the parser, into the same addon table, as the client loads it.
		for _, module in ipairs({ "EffectRules", "EffectParser", "EffectFormat", "Effect" }) do
			assert(loadfile(Addon.ROOT .. Addon.Path(module)))(Addon.NAME, ns)
		end
	end)

	it("builds nothing while the addon loads", function()
		assert.same({}, built)
	end)

	it("builds only the client's language, once", function()
		ns.Effect.SetLocale("deDE")
		ns.Effect.Parse("Stellt im Verlauf von 18 Sek. 72 Punkt(e) Gesundheit wieder her. Ihr müsst beim Essen sitzen bleiben.")
		ns.Effect.Parse("Stellt im Verlauf von 18 Sek. insgesamt 191 Mana wieder her. Ihr müsst beim Trinken sitzen bleiben.")
		assert.same({ deDE = 1 }, built)
	end)

	it("still gives the reference language's rules to tools that read them", function()
		assert.truthy(#ns.EffectRules.list > 0)
		assert.truthy(next(ns.EffectRules.byKey))
		assert.same({ [ns.EffectLanguages.DEFAULT] = 1 }, built)
	end)
end)
