local Addon = require("tests.helpers.addon")

describe("EffectParser", function()
	local Parser

	before_each(function()
		Parser = Addon.Load({ "core/EffectLex.lua", "core/EffectRules.lua", "core/EffectParser.lua" }).EffectParser
	end)

	describe("partial texts", function()
		local function Reason(text) return Parser.Parse(text).partial end

		it("flags empty text and holes at the start or end", function()
			assert.equals("empty", Reason(""))
			assert.equals("empty", Reason("   "))
			assert.equals("leading-space", Reason(" If you spend at least 10 sec eating, you will become well fed and gain 1 Stamina for 15 min."))
			assert.equals("trailing-space", Reason("Restores 72 health over 18 sec.  Must remain seated while eating. "))
		end)

		it("flags two spaces inside a sentence, but not after a full stop", function()
			assert.equals("gap", Reason("Restores 72 health over 18 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain  for 15 min."))
			assert.is_nil(Reason("Restores 72 health over 18 sec.  Must remain seated while eating."))
			assert.is_nil(Reason("Restores 2326 health over 27 sec.   Must remain seated while eating."))
		end)

		it("flags add-on sentences without the part they add to", function()
			assert.equals("missing-restore", Reason("If you spend at least 10 sec eating, you will become well fed and gain 1 Stamina for 15 min."))
			assert.equals("missing-restore", Reason("Must remain seated while drinking."))
			assert.equals("missing-restore", Reason("Also increases your Strength by 10 for 10 min."))
			assert.equals("missing-restore", Reason("Serve a delicious feast that lasts for 3 min and serves up to 40 players.\n\n Food\n (5 Min Cooldown)"))
			assert.equals("missing-buff", Reason("Restores 72 health over 18 sec.  Must remain seated while eating. Additionally, experience gained from kills is increased by 5%."))
		end)

		it("does not flag texts that stand alone", function()
			assert.is_nil(Reason("Occasionally belch flame at enemies struck in melee for the next 10 min."))
			assert.is_nil(Reason("Eat me. (10 Sec Cooldown)"))
			assert.is_nil(Reason("Increases Stamina by 10 for 15 min and gets you drunk to boot.  Green means it's good!"))
			assert.is_nil(Reason("Stellt 61 Gesundheit wieder her."))
		end)
	end)

	describe("cache", function()
		it("returns the same table for the same text", function()
			local text = "Restores 72 health over 18 sec.  Must remain seated while eating."
			assert.truthy(Parser.Parse(text) == Parser.Parse(text))
		end)

		it("does not cache partial results", function()
			local text = "Restores 72 health over 18 sec.  Must remain seated while eating. "
			local first = Parser.Parse(text)
			assert.truthy(first.partial)
			assert.truthy(first ~= Parser.Parse(text))
		end)

		it("starts over when full", function()
			Parser.CACHE_LIMIT = 2
			local a = Parser.Parse("Restores 1 health.")
			Parser.Parse("Restores 2 health.")
			Parser.Parse("Restores 3 health.")
			assert.truthy(a ~= Parser.Parse("Restores 1 health."))
		end)
	end)

	it("keeps the text with client codes expanded", function()
		assert.equals("Eat me. (1 Sec Cooldown)", Parser.Parse("Eat me. (1 |4Sec:Sec; Cooldown)").text)
	end)
end)
