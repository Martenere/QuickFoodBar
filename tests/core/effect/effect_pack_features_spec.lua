-- What a language pack can ask of the parser beyond words and patterns, through EffectParser with
-- the made-up language "xxXX": captures in another order, abbreviations that do not end a sentence,
-- and rewrite rules that run before matching.
local Addon = require("tests.helpers.addon")

describe("effect language pack features", function()
	local ns

	before_each(function()
		ns = Addon.Load({ "EffectLex", "enUS", "EffectRules", "EffectParser" })
		ns.EffectLanguages.Register("xxXX", function()
			local pack = ns.EffectLanguages.builders[ns.EffectLanguages.DEFAULT]()
			local words = pack.words
			words.resources = { hp = "health" }
			words.seconds = { ["sek."] = 1, sek = 1 }
			words.abbreviations = { "sek." }
			words.seated = { munching = "eating" }
			-- "points" is filler; "for N sek." moves to the end.
			words.rewrite = { { " points", "" }, { "^(.-) for ({NUM} %S+) (.+)$", "%1 %3 for %2" } }
			pack.sentences = {
				-- Duration first, amount second: the kind takes (list, n, unit).
				{ name = "restoreOver", kind = "restoreOver", keys = { "during" }, order = { 3, 1, 2 },
					pattern = "^During ({NUM}) (%S+) gain (.+)$" },
				{ name = "seated", kind = "seated", keys = { "sit" }, needs = "restore", pattern = "^Sit while (%a+)$" },
				{ name = "statChange", kind = "statChange", keys = { "raises" }, pattern = "^(.+) for ({NUM}) (%S+)$" },
			}
			pack.words.change = "^(%a+) (.+) by (.+)$"
			pack.words.signs = { raises = 1 }
			pack.words.stats = { stamina = "stamina" }
			return pack
		end)
		ns.EffectParser.SetLocale("xxXX")
	end)

	it("hands the kind its captures in the order the pack names", function()
		local effect = ns.EffectParser.Parse("During 18 sek. gain 72 hp. Sit while munching.")
		assert.same({ { resource = "health", amount = 72, timing = "over", seconds = 18 } }, effect.restores)
	end)

	it("does not end a sentence at an abbreviation", function()
		local effect = ns.EffectParser.Parse("During 18 sek. gain 72 hp. Sit while munching.")
		assert.equals(0, #effect.other)
		assert.equals("eating", effect.seated)
	end)

	it("rewrites a sentence before matching, so other word orders and filler words fit the patterns", function()
		local effect = ns.EffectParser.Parse("During 18 sek. gain 72 points hp. Raises Stamina for 5 sek. by 10.")
		assert.equals(72, effect.restores[1].amount)
		assert.equals(1, #effect.buffs)
		assert.equals("stamina", effect.buffs[1].stat)
		assert.equals(10, effect.buffs[1].amount)
		assert.equals(5, effect.buffs[1].seconds)
	end)
end)
