local Addon = require("tests.helpers.addon")

-- The rule behind the generated camp and weapon IDs, on texts from the client (enUS, 1.60.1).
describe("BuffRule", function()
	local Rule = Addon.Load({ "BuffRule" }).BuffRule

	local CAMP = {
		"Builds a basic campfire that allows cooking and the placement of up to 3 additional camp features. Players sitting or crafting nearby for 1 min will gain benefits from other camp features.",
		"Builds a tent that allows you and others sitting nearby to increase Rested experience to 5% of a level. No effect if Rested experience already exceeds that value.\r\n\r\nRequires a Campfire nearby. All camping features share a cooldown of 1 |4hour:hrs;.",
		"Lay out Cookie's Feast that contains Stamina-boosting food.  Requires a Cooking Fire nearby. All camping features share a cooldown of 1 |4hour:hrs;.",
	}
	local WEAPON = {
		"Increase the damage of a blunt weapon by 3 for 30 minutes. (1 |4Sec:Sec; Cooldown)",
		"Increase sharp weapon damage by 2 for 30 minutes. (1 |4Sec:Sec; Cooldown)",
		"While applied to target weapon it increases spell damage against undead by up to 60. Lasts for 1 hour. (1 |4Sec:Sec; Cooldown)",
		"Coats a weapon with poison that lasts for 30 minutes.\r\nEach strike has a 20% chance of poisoning the enemy which instantly inflicts 16 to 20 Nature damage.  60 charges.",
	}
	local NEITHER = {
		"Eat a handful and make up for lost time on the trail!", -- Student Fodder
		"Increases Strength by 25 when consumed. Effect lasts for 60 minutes.", -- R.O.I.D.S.
		"Teaches you a new Engraving ability.", -- a rune
		"When applied to your fishing pole, increases Fishing by 25 for 10 min.", -- a lure
		"Enchants a weapon to have a 15% chance to inflict 9 to 13 Fire damage to all enemies within 3 yards. (1 |4Sec:Sec; Cooldown)",
		"Use on Hypnotic Blade to create a powerful weapon.",
	}

	it("picks the camp items", function()
		for _, text in ipairs(CAMP) do assert.equals("camp", Rule.Kind({ use = text }), text) end
	end)

	it("picks the items that put an effect on a weapon for a time: stones, oils and poisons", function()
		for _, text in ipairs(WEAPON) do assert.equals("weapon", Rule.Kind({ use = text }), text) end
	end)

	it("leaves other consumables out, fishing lures among them", function()
		for _, text in ipairs(NEITHER) do assert.is_nil(Rule.Kind({ use = text }), text) end
	end)

	it("judges an item without a Use line by its spell description", function()
		assert.equals("weapon", Rule.Kind({ spell = WEAPON[1] }))
		assert.equals("weapon", Rule.Kind({ use = "", spell = WEAPON[3] }))
		assert.equals("camp", Rule.Kind({ spell = CAMP[1] }))
	end)

	it("cannot judge an item with no text at all", function()
		assert.is_nil(Rule.Kind({}))
		assert.is_nil(Rule.Text({ use = "", spell = "" }))
	end)

	it("judges only the consumables the client files under Other", function()
		assert.is_true(Rule.Judges(0, 8))
		assert.is_false(Rule.Judges(0, 5))
		assert.is_false(Rule.Judges(15, 8))
	end)
end)
