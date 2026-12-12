local Addon = require("tests.helpers.addon")

describe("Effect", function()
	local Effect = Addon.Load({ "core/Effect.lua" }).Effect
	local function Short(text) return Effect.Short(Effect.Parse(text)) end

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
			assert.equals("Restores 61.2 health over 18 sec.", Effect.Describe("Restores 61.2 health over 18 sec.", true))
		end)

		it("returns the summary by default", function()
			assert.equals("61 HP (3/s)", Effect.Describe("Restores 61.2 health over 18 sec.", false))
		end)

		it("returns nil for no text", function()
			assert.is_nil(Effect.Describe(nil, true))
			assert.is_nil(Effect.Describe("", false))
		end)
	end)

	describe("HasBonus", function()
		it("is false for health or mana only", function()
			assert.is_false(Effect.HasBonus("Restores 61.2 health over 18 sec."))
			assert.is_false(Effect.HasBonus("Restores 2148 health and 4410 mana over 30 sec."))
		end)

		it("is true for a well fed buff or an experience bonus", function()
			assert.is_true(Effect.HasBonus("you will become well fed and gain 12 Stamina and Spirit for 15 min."))
			assert.is_true(Effect.HasBonus("Increases experience gained from killing monsters by 10% for 1 hour."))
		end)

		it("is false for no text", function()
			assert.is_false(Effect.HasBonus(nil))
		end)
	end)

	describe("Wasted", function()
		local FOOD = "Restores 61.2 health over 18 sec."
		local DRINK = "Restores 436.8 mana over 21 sec."
		local BOTH = "Restores 2148 health and 4410 mana over 30 sec."
		local BUFF = "Restores 874.8 health over 27 sec.  you will become well fed and gain 12 Stamina and Spirit for 15 min."

		it("is true for food at full health", function()
			assert.is_true(Effect.Wasted(FOOD, true, false))
			assert.is_false(Effect.Wasted(FOOD, false, true))
		end)

		it("is true for a drink at full mana", function()
			assert.is_true(Effect.Wasted(DRINK, false, true))
			assert.is_false(Effect.Wasted(DRINK, true, false))
		end)

		it("needs both full for health and mana items", function()
			assert.is_false(Effect.Wasted(BOTH, true, false))
			assert.is_true(Effect.Wasted(BOTH, true, true))
		end)

		it("is never true for an item with a bonus", function()
			assert.is_false(Effect.Wasted(BUFF, true, true))
		end)

		it("is false for unknown or no text", function()
			assert.is_false(Effect.Wasted("Summons a friendly cat.", true, true))
			assert.is_false(Effect.Wasted(nil, true, true))
		end)
	end)
end)
