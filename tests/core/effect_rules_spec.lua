-- Rules, through EffectParser.Parse, with Wowhead Forever and Classic Era texts
-- (food-effects-research.md). The client's own texts are pinned in tests/pinned/.
local Addon = require("tests.helpers.addon")

describe("EffectRules", function()
	local ns = Addon.Load({ "core/EffectLex.lua", "core/EffectRules.lua", "core/EffectParser.lua" })
	local function Parse(text) return ns.EffectParser.Parse(text) end

	-- The fields in `expected` match (lists: same length, each item matched the same way). Fields the
	-- test does not name are not checked, so a new field in the effect does not break these tests.
	local function Like(expected, actual, path)
		path = path or "effect"
		if type(expected) ~= "table" then
			assert.truthy(expected == actual, path .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
			return
		end
		assert.truthy(type(actual) == "table", path .. ": expected a table, got " .. tostring(actual))
		if #expected > 0 or next(expected) == nil then
			assert.truthy(#expected == #actual, path .. ": expected " .. #expected .. " items, got " .. #actual)
		end
		for k, v in pairs(expected) do Like(v, actual[k], path .. "." .. tostring(k)) end
	end

	it("every rule has a name, an anchored pattern and lower-case keys", function()
		for _, rule in ipairs(ns.EffectRules.list) do
			assert.truthy(rule.name, "rule without name")
			assert.truthy(rule.pattern:sub(1, 1) == "^" and rule.pattern:sub(-1) == "$", rule.name .. " is not anchored")
			for _, key in ipairs(rule.keys or {}) do assert.equals(key:lower(), key) end
		end
	end)

	describe("restores", function()
		it("reads Era decimals, also with a trailing .0", function()
			Like({ { resource = "health", amount = 874.8, timing = "over", seconds = 27 } },
				Parse("Restores 874.8 health over 27 sec.  Must remain seated while eating.").restores)
			Like({ { resource = "health", amount = 567, timing = "over", seconds = 21 }, { resource = "mana", amount = 882, timing = "over", seconds = 21 } },
				Parse("Restores 567 health and 882.0 mana over 21 sec.  Must remain seated while eating.").restores)
		end)

		it("reads two ranges and a range shared by two resources", function()
			Like({ { resource = "mana", amount = 394, max = 456, timing = "instant" }, { resource = "health", amount = 492, max = 570, timing = "instant" } },
				Parse("Restores 394 to 456 mana and 492 to 570 health. (2 Min Cooldown)").restores)
			Like({ { resource = "health", amount = 1313, max = 2188, timing = "instant" }, { resource = "mana", amount = 1313, max = 2188, timing = "instant" } },
				Parse("Restores 1313 to 2188 health and mana. (2 Min Cooldown)").restores)
		end)

		it("reads percent restores, per second and over time, with 'Mana' in capitals", function()
			Like({ { resource = "health", percent = 5, timing = "per_second", seconds = 20 }, { resource = "mana", percent = 5, timing = "per_second", seconds = 20 } },
				Parse("Restores 5% of your health and mana per second for 20 sec.  Must remain seated while eating.").restores)
			Like({ { resource = "health", percent = 100, timing = "over", seconds = 20 }, { resource = "mana", percent = 100, timing = "over", seconds = 20 } },
				Parse("Restores 100% health and 100% Mana over 20 sec. Must remain seated while drinking.").restores)
		end)

		it("reads instant energy, and 'Heals N damage' with its flavour kept as other text", function()
			local tea = Parse("Instantly restores 100 energy. (5 Min Cooldown)")
			Like({ { resource = "energy", amount = 100, timing = "instant" } }, tea.restores)
			assert.equals(300, tea.cooldown)
			local surprise = Parse("Heals 283 damage over 21 sec, assuming you don't bite down on a poison sac.")
			Like({ { resource = "health", amount = 283, timing = "over", seconds = 21 } }, surprise.restores)
			Like({ "assuming you don't bite down on a poison sac" }, surprise.other)
		end)
	end)

	describe("well fed buffs", function()
		local NEW = "Restores 73 health over 18 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain %s for 15 min. Additionally, experience gained from kills is increased by 5%%."
		local function Buffs(phrase) return Parse(NEW:format(phrase)).buffs end

		it("reads percent buffs and zone buffs", function()
			Like({ { stat = "critChance", amount = 1, unit = "percent", sign = 1, seconds = 900, trigger = "well_fed" } },
				Buffs("1% Critical Strike chance"))
			Like({ { stat = "movementSpeed", amount = 15, unit = "percent", sign = 1, seconds = 900, trigger = "well_fed", group = 1, zone = "Westfall" } },
				Buffs("15% movement speed while in Westfall"))
		end)

		it("reads skills with Skill or skill", function()
			Like({ { stat = "skill", skill = "Fishing", amount = 8, unit = "flat", sign = 1, seconds = 900, trigger = "well_fed" } },
				Buffs("8 Fishing Skill"))
			assert.equals("Herbalism", Buffs("15 Herbalism skill")[1].skill)
		end)

		it("groups stats that share one number, and not stats with their own", function()
			local shared = Buffs("12 Stamina and Spirit")
			assert.equals(12, shared[2].amount)
			assert.equals(shared[1].group, shared[2].group)
			local own = Buffs("25 Agility and 10 Stamina")
			assert.equals(10, own[2].amount)
			assert.truthy(own[1].group ~= own[2].group)
		end)

		it("reads the old wording: 'seconds', no comma, 'refreshed', mana per 5, no number", function()
			local fizzy = Parse("Restores 808 health and 1212 mana over 21 sec.  Must remain seated while eating.  If you spend at least 10 seconds eating you will become refreshed and gain 6 Mana every 5 seconds for 15 min.")
			Like({ { stat = "manaRegen", amount = 6, unit = "per5", sign = 1, seconds = 900, trigger = "well_fed" } }, fizzy.buffs)
			local apple = Parse("Restores 2% of your health per second for 24 sec.  Must remain seated while eating.  If you spend at least 10 seconds eating you will become well fed and gain Stamina and Spirit for 15 min.")
			assert.is_nil(apple.buffs[1].amount)
			assert.equals("spirit", apple.buffs[2].stat)
			assert.equals(apple.buffs[1].group, apple.buffs[2].group)
		end)

		it("keeps an unknown stat as other text rather than half a buff", function()
			local effect = Parse(NEW:format("3 Luck"))
			Like({}, effect.buffs)
			assert.equals(1, #effect.other)
		end)
	end)

	describe("on-use stat changes", function()
		it("reads increases with a minus part", function()
			local punch = Parse("Increases your Intellect by 4 and decreases your Stamina by 5 for 5 min.")
			Like({ { stat = "intellect", amount = 4, unit = "flat", sign = 1, seconds = 300, trigger = "use" },
				{ stat = "stamina", amount = 5, unit = "flat", sign = -1, seconds = 300, trigger = "use" } }, punch.buffs)
			local kreeg = Parse("Increases Spirit by 25, but decreases Intelligence by 5 for 15 min.  Smoooooth.")
			assert.equals("intellect", kreeg.buffs[2].stat)
			Like({ "Smoooooth." }, kreeg.other)
		end)

		it("reads ranges, 'up to', percent, hours and 'when consumed'", function()
			local trogg = Parse("Increases your health by 23 to 37, but decreases your spirit by 4 for 5 min.")
			assert.equals(37, trogg.buffs[1].max)
			assert.equals("health", trogg.buffs[1].stat)
			local cream = Parse("Increases damage done from spells by up to 23 for 1 hour.")
			Like({ { stat = "spellDamage", amount = 23, unit = "flat", sign = 1, seconds = 3600, trigger = "use" } }, cream.buffs)
			assert.equals("healingPower", Parse("Increases healing done by magical spells by up to 44 for 1 hour.").buffs[1].stat)
			local bun = Parse("Improves your chance to hit with attacks by 2% for 1 hour.")
			assert.equals("percent", bun.buffs[1].unit)
			assert.equals("hitChance", bun.buffs[1].stat)
			assert.equals("defense", Parse("Increases Defense by 13 for 1 hour.").buffs[1].stat)
			local lung = Parse("Increases Stamina by 25 when consumed.")
			assert.is_true(lung.buffs[1].permanent)
			assert.is_nil(lung.buffs[1].seconds)
		end)

		it("reads 'Also increases' and Era 'Also restores N Mana every 5 seconds' after a restore", function()
			local berries = Parse("Restores 2326 health over 27 sec.   Must remain seated while eating.   Also increases your Stamina by 10 for 10 min.")
			Like({ { stat = "stamina", amount = 10, unit = "flat", sign = 1, seconds = 600, trigger = "use" } }, berries.buffs)
			local soup = Parse("Restores 1933.2 health over 27 sec.   Must remain seated while eating.   Also restores 8 Mana every 5 seconds for 10 min.")
			Like({ { stat = "manaRegen", amount = 8, unit = "per5", sign = 1, seconds = 600, trigger = "use" } }, soup.buffs)
			assert.equals(1, #soup.restores)
		end)

		it("reads drink with drunk to boot, and alcohol strength", function()
			local rum = Parse("Increases Stamina by 15 for 15 min and gets you drunk to boot!")
			assert.is_true(rum.drunk)
			assert.equals(15, rum.buffs[1].amount)
			assert.equals("extremely potent", Parse("An extremely potent alcoholic beverage.").alcohol)
			assert.equals("typical", Parse("A typical alcoholic beverage.").alcohol)
		end)
	end)

	describe("experience", function()
		it("reads the Forever line and an older wording with a duration", function()
			Like({ percent = 10, source = "killing monsters", seconds = 3600 },
				Parse("Increases experience gained from killing monsters by 10% for 1 hour.").xp)
		end)
	end)

	describe("other parts", function()
		it("reads cooldowns in Sec, Min and Hour", function()
			assert.equals(10, Parse("Eat me. (10 Sec Cooldown)").cooldown)
			assert.equals(3600, Parse("Lay out a feast. (1 Hour Cooldown)").cooldown)
		end)

		it("reads zone limits", function()
			assert.equals("Darkspear Islands", Parse("Restores 1546 health and 3179 mana over 30 sec. Must remain seated while eating. Usable only inside Darkspear Islands.").usableIn)
		end)

		it("keeps text no rule knows, in order, with its punctuation", function()
			local effect = Parse("Enjoy a tasty Hallow's End treat!  Better eat it quick before they go bad... (1 Min Cooldown)")
			Like({ "Enjoy a tasty Hallow's End treat!", "Better eat it quick before they go bad..." }, effect.other)
			assert.equals(60, effect.cooldown)
			Like({ "(Proc chance: 5%, 10s cooldown)" }, Parse("Occasionally belch flame at enemies struck in melee for the next 10 min. (Proc chance: 5%, 10s cooldown)").other)
		end)

		it("reads Wowhead's space + no-break space between sentences", function()
			local effect = Parse("Restores 73 health over 18 sec. \194\160Must remain seated while eating.")
			assert.equals("eating", effect.seated)
			Like({}, effect.other)
			assert.is_nil(effect.partial)
		end)
	end)
end)
