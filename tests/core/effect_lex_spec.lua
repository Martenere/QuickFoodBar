local Addon = require("tests.helpers.addon")

describe("EffectLex", function()
	local Lex = Addon.Load({ "core/EffectLex.lua" }).EffectLex

	local function Clean(text)
		local out = {}
		for i, sentence in ipairs(Lex.Sentences(text)) do out[i] = sentence.clean end
		return out
	end

	describe("Expand", function()
		it("expands the client's singular/plural codes by the number before them", function()
			assert.equals("(1 Sec Cooldown)", Lex.Expand("(1 |4Sec:Sec; Cooldown)"))
			assert.equals("(5 Min Cooldown)", Lex.Expand("(5 |4Min:Min; Cooldown)"))
			assert.equals("(2 Hours Cooldown)", Lex.Expand("(2 |4Hour:Hours; Cooldown)"))
			assert.equals("(1 Hour Cooldown)", Lex.Expand("(1 |4Hour:Hours; Cooldown)"))
		end)

		it("takes the plural of a code without a number, and drops colour codes and no-break spaces", function()
			assert.equals("Seconds", Lex.Expand("|4Second:Seconds;"))
			assert.equals("Restores 5 health.  Must", Lex.Expand("|cffffffffRestores|r 5 health.\194\160 Must"))
		end)

		it("keeps spacing and line breaks", function()
			local text = "Serve a feast.\n\n Food\nRestores 2,451 health over 30 sec.  Must remain seated while eating."
			assert.equals(text, Lex.Expand(text))
		end)
	end)

	describe("Sentences", function()
		it("splits on full stops followed by a space, not inside numbers", function()
			assert.same({ "Restores 61.2 health over 18 sec", "Must remain seated while eating" },
				Clean("Restores 61.2 health over 18 sec.  Must remain seated while eating."))
		end)

		it("keeps a cooldown after a percent as its own sentence", function()
			assert.same({ "Additionally, experience gained from kills is increased by 5%", "(1 Sec Cooldown)" },
				Clean("Additionally, experience gained from kills is increased by 5%. (1 Sec Cooldown)"))
		end)

		it("splits lines and skips empty ones", function()
			assert.same({ "Serve a feast", "Food", "Restores 5 health" }, Clean("Serve a feast.\n\n Food\nRestores 5 health."))
		end)

		it("handles one, two or three spaces, ! and ...", function()
			assert.same({ "A", "B", "C", "D", "Also packs quite a kick" }, Clean("A. B.  C.   D!  Also packs quite a kick..."))
		end)

		it("keeps the end punctuation in raw", function()
			assert.equals("Green means it's good!", Lex.Sentences("Grog.  Green means it's good!")[2].raw)
		end)
	end)

	it("reads numbers with thousands separators and decimals", function()
		assert.equals(3525, Lex.Number("3,525"))
		assert.equals(874.8, Lex.Number("874.8"))
		assert.equals(378, Lex.Number("378.0"))
	end)

	it("turns durations into seconds", function()
		assert.equals(900, Lex.Seconds("15", "min"))
		assert.equals(3600, Lex.Seconds(1, "hour"))
		assert.equals(10, Lex.Seconds("10", "Sec"))
		assert.equals(20, Lex.Seconds("20", "seconds"))
		assert.is_nil(Lex.Seconds("2", "fortnights"))
	end)

	it("knows stat words in any case, with or without 'your'", function()
		assert.equals("intellect", Lex.Stat("Intelligence"))
		assert.equals("spirit", Lex.Stat("your spirit"))
		assert.equals("healingPower", Lex.Stat("healing done by magical spells"))
		local key, unit = Lex.Stat("Mana every 5 seconds")
		assert.equals("manaRegen", key)
		assert.equals("per5", unit)
		local skill, _, name = Lex.Stat("Fishing Skill")
		assert.equals("skill", skill)
		assert.equals("Fishing", name)
		assert.is_nil(Lex.Stat("Luck"))
	end)

	it("splits lists on commas with a space and on 'and'", function()
		assert.same({ "25 Spell Damage", "55 Healing Power", "10 Stamina" }, Lex.Items("25 Spell Damage, 55 Healing Power, and 10 Stamina"))
		assert.same({ "2,584 health", "4,240 mana" }, Lex.Items("2,584 health and 4,240 mana"))
	end)

	it("reads amounts: plain, range, percent, 'up to'", function()
		local amount, rest = Lex.Amount("875 to 1,125 health")
		assert.same({ amount = 875, max = 1125 }, amount)
		assert.equals("health", rest)
		amount, rest = Lex.Amount("2% of your health")
		assert.same({ amount = 2, percent = true }, amount)
		assert.equals("of your health", rest)
		amount, rest = Lex.Amount("up to 23")
		assert.same({ amount = 23 }, amount)
		assert.equals("", rest)
		amount, rest = Lex.Amount("Stamina")
		assert.same({}, amount)
		assert.equals("Stamina", rest)
	end)
end)
