local Addon = require("tests.helpers.addon")

describe("Effect", function()
	local Effect = Addon.Load({ "core/EffectLex.lua", "core/EffectRules.lua", "core/EffectParser.lua",
		"core/EffectFormat.lua", "core/Effect.lua" }).Effect
	local function Short(text) return Effect.Short(Effect.Parse(text)) end
	-- Describe, HasBonus and Resource take the parsed effect (one parse per item, not one per call).
	local function Describe(text, full) return Effect.Describe(Effect.Parse(text), full) end
	local function HasBonus(text) return Effect.HasBonus(Effect.Parse(text)) end
	local function Resource(text) return Effect.Resource(Effect.Parse(text)) end

	it("summarizes health food", function()
		assert.equals("61 HP (3/s)", Short("Restores 61.2 health over 18 sec.  Must remain seated while eating."))
	end)

	it("summarizes drinks", function()
		assert.equals("1345 MP (45/s)", Short("Restores 1344.6 mana over 30 sec.  Must remain seated while drinking."))
	end)

	it("summarizes health and mana together", function()
		assert.equals("2148 HP (72/s) · 4410 MP (147/s)", Short("Restores 2148 health and 4410 mana over 30 sec."))
	end)

	it("summarizes well fed buffs", function()
		local text = "Restores 874.8 health over 27 sec.  Must remain seated while eating.  If you spend at least 10 seconds eating you will become well fed and gain 12 Stamina and Spirit for 15 min."
		assert.equals("875 HP (32/s) · +12 Sta/Spi", Short(text))
	end)

	it("summarizes a single stat buff", function()
		assert.equals("+20 Str", Short("If you spend at least 10 seconds eating you will become well fed and gain 20 Strength for 15 min."))
	end)

	it("leaves out the rate without a duration", function()
		assert.equals("500 HP", Short("Restores 500 health."))
	end)

	it("drops the word skill from skill buffs", function()
		assert.equals("+5 Fishing", Short("you will become well fed and gain 5 Fishing skill for 10 min."))
	end)

	it("summarizes an experience bonus", function()
		assert.equals("+10% XP", Short("Increases experience gained from killing monsters by 10% for 1 hour."))
	end)

	it("gives no summary for unknown text", function()
		assert.is_nil(Short("Summons a friendly cat."))
	end)

	describe("Describe", function()
		it("returns the full text when asked", function()
			assert.equals("Restores 61.2 health over 18 sec.", Describe("Restores 61.2 health over 18 sec.", true))
		end)

		it("returns the summary by default", function()
			assert.equals("61 HP (3/s)", Describe("Restores 61.2 health over 18 sec.", false))
		end)

		it("returns the full text when it has no summary", function()
			assert.equals("Summons a friendly cat.", Describe("Summons a friendly cat.", false))
			assert.equals("Stellt 61 Gesundheit wieder her.", Describe("Stellt 61 Gesundheit wieder her.", false))
		end)

				it("returns nil for no text", function()
			assert.is_nil(Describe(nil, true))
			assert.is_nil(Describe("", false))
		end)
	end)

	describe("HasBonus", function()
		it("is false for health or mana only", function()
			assert.is_false(HasBonus("Restores 61.2 health over 18 sec."))
			assert.is_false(HasBonus("Restores 2148 health and 4410 mana over 30 sec."))
		end)

		it("is true for a well fed buff or an experience bonus", function()
			assert.is_true(HasBonus("you will become well fed and gain 12 Stamina and Spirit for 15 min."))
			assert.is_true(HasBonus("Increases experience gained from killing monsters by 10% for 1 hour."))
		end)

		it("is false for no text", function()
			assert.is_false(HasBonus(nil))
		end)
	end)

	describe("Resource", function()
		it("names the resource the item restores", function()
			assert.equals("health", Resource("Restores 61.2 health over 18 sec."))
			assert.equals("mana", Resource("Restores 436.8 mana over 21 sec."))
			assert.equals("both", Resource("Restores 2148 health and 4410 mana over 30 sec."))
		end)

		it("is nil for an item with a bonus", function()
			local text = "Restores 874.8 health over 27 sec.  you will become well fed and gain 12 Stamina and Spirit for 15 min."
			assert.is_nil(Resource(text))
		end)

		it("is nil for unknown or no text", function()
			assert.is_nil(Resource("Summons a friendly cat."))
			assert.is_nil(Resource(nil))
		end)
	end)
end)
