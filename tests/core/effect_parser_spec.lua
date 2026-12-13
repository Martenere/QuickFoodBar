local Addon = require("tests.helpers.addon")

describe("EffectParser", function()
	local Parser

	before_each(function()
		Parser = Addon.Load({ "core/EffectLex.lua", "core/EffectRules.lua", "core/EffectParser.lua" }).EffectParser
	end)

	describe("partial texts", function()
		local function Flagged(text) return Parser.Parse(text).partial ~= nil end

		it("flags empty text and holes at the start or end", function()
			assert.is_true(Flagged(""))
			assert.is_true(Flagged("   "))
			assert.is_true(Flagged(" If you spend at least 10 sec eating, you will become well fed and gain 1 Stamina for 15 min."))
			assert.is_true(Flagged("Restores 72 health over 18 sec.  Must remain seated while eating. "))
		end)

		it("flags two spaces inside a sentence, but not after a full stop", function()
			assert.is_true(Flagged("Restores 72 health over 18 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain  for 15 min."))
			assert.is_false(Flagged("Restores 72 health over 18 sec.  Must remain seated while eating."))
			assert.is_false(Flagged("Restores 2326 health over 27 sec.   Must remain seated while eating."))
		end)

		it("flags add-on sentences without the part they add to", function()
			assert.is_true(Flagged("If you spend at least 10 sec eating, you will become well fed and gain 1 Stamina for 15 min."))
			assert.is_true(Flagged("Must remain seated while drinking."))
			assert.is_true(Flagged("Also increases your Strength by 10 for 10 min."))
			assert.is_true(Flagged("Serve a delicious feast that lasts for 3 min and serves up to 40 players.\n\n Food\n (5 Min Cooldown)"))
			assert.is_true(Flagged("Restores 72 health over 18 sec.  Must remain seated while eating. Additionally, experience gained from kills is increased by 5%."))
		end)

		it("does not flag texts that stand alone", function()
			assert.is_false(Flagged("Occasionally belch flame at enemies struck in melee for the next 10 min."))
			assert.is_false(Flagged("Eat me. (10 Sec Cooldown)"))
			assert.is_false(Flagged("Increases Stamina by 10 for 15 min and gets you drunk to boot.  Green means it's good!"))
			assert.is_false(Flagged("Stellt 61 Gesundheit wieder her."))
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

	describe("reading text", function()
		local function Parse(text) return Parser.Parse(text) end

		it("expands the client's singular/plural codes, and keeps them in the text", function()
			assert.equals("Eat me. (1 Sec Cooldown)", Parse("Eat me. (1 |4Sec:Sec; Cooldown)").text)
			assert.equals(7200, Parse("Lay out a feast. (2 |4Hour:Hours; Cooldown)").cooldown)
			assert.equals("Lay out a feast. (2 Hours Cooldown)", Parse("Lay out a feast. (2 |4Hour:Hours; Cooldown)").text)
		end)

		it("ignores colour codes and no-break spaces", function()
			local effect = Parse("|cffffffffRestores 5 health over 5 sec.|r\194\160 Must remain seated while eating.")
			assert.equals(5, effect.restores[1].amount)
			assert.equals("eating", effect.seated)
			assert.same({}, effect.other)
		end)

		it("reads thousands separators and decimals, and does not split sentences inside numbers", function()
			assert.equals(3525, Parse("Restores 3,525 mana over 30 sec.").restores[1].amount)
			assert.equals(874.8, Parse("Restores 874.8 health over 27 sec.").restores[1].amount)
			assert.equals(378, Parse("Restores 378.0 health over 21 sec.").restores[1].amount)
		end)

		it("splits on line breaks and on one, two or three spaces after a stop, and keeps '...' text whole", function()
			local nog = Parse("Restores 73 health over 18 sec.  Must remain seated while eating.   If you spend at least 10 seconds eating you will become well fed and gain 2 Stamina and Spirit for 15 min.  Also packs quite a kick...")
			assert.equals(2, #nog.buffs)
			assert.same({ "Also packs quite a kick..." }, nog.other)
			local feast = Parse("Serve a delicious feast that lasts for 3 min and serves up to 40 players.\n\n Food\nRestores 2,451 health over 30 sec.")
			assert.equals(1, #feast.restores)
			assert.same({}, feast.other)
		end)

		it("keeps a sentence with an unknown time unit as text", function()
			assert.same({ "Restores 5 health over 2 fortnights." }, Parse("Restores 5 health over 2 fortnights.").other)
		end)
	end)
end)
