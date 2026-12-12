local Addon = require("tests.helpers.addon")

describe("EffectFormat", function()
	local ns, LABELS

	before_each(function()
		ns = Addon.Load({ "core/EffectLex.lua", "core/EffectRules.lua", "core/EffectParser.lua", "core/EffectFormat.lua" })
	end)

	local function Short(text) return ns.EffectFormat.Summary(ns.EffectParser.Parse(text), "short") end
	local function Long(text) return ns.EffectFormat.Summary(ns.EffectParser.Parse(text), "long") end

	local FILET = "Restores 2,451 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating you will become Well Fed and gain 25 Agility and 10 Stamina for 15 min."
	local WOLF = "Restores 72 health over 18 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 1 Agility for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)"

	describe("short", function()
		it("shows restores with their rate per second", function()
			assert.equals("3525 MP (118/s)", Short("Restores 3,525 mana over 30 sec.  Must remain seated while drinking."))
			assert.equals("2584 HP (86/s) · 4240 MP (141/s)", Short("Restores 2,584 health and 4,240 mana over 30 sec.  Must remain seated while eating."))
		end)

		it("shows instant, range and percent restores", function()
			assert.equals("30 HP · 57 MP (6/s)", Short("Instantly heals 30 damage.  Also restores 57 mana over 10 sec.  Must remain seated while drinking."))
			assert.equals("875-1125 HP", Short("Restores 875 to 1,125 health."))
			assert.equals("50% HP (2%/s)", Short("Restores 2% of your health per second for 25 sec.  Must remain seated while eating."))
			assert.equals("100% HP (5%/s) · 100% MP (5%/s)", Short("Restores 100% health and 100% Mana over 20 sec. Must remain seated while drinking."))
			assert.equals("100 Energy", Short("Instantly restores 100 energy. (5 Min Cooldown)"))
		end)

		it("shows buffs, grouped, and the experience bonus", function()
			assert.equals("2451 HP (82/s) · +25 Agi, +10 Sta", Short(FILET))
			assert.equals("72 HP (4/s) · +1 Agi · +5% XP", Short(WOLF))
			assert.equals("875 HP (32/s) · +12 Sta/Spi", Short("Restores 874.8 health over 27 sec.  Must remain seated while eating.  If you spend at least 10 seconds eating you will become well fed and gain 12 Stamina and Spirit for 15 min."))
		end)

		it("shows percent, zone, skill, minus, range and number-less buffs", function()
			assert.equals("+1% Crit", Short("Restores 1 health over 1 sec. If you spend at least 10 sec eating, you will become well fed and gain 1% Critical Strike chance for 15 min."):match("· (.+)$"))
			assert.equals("+15% Speed (Westfall)", Short("Restores 1 health over 1 sec. If you spend at least 10 sec eating, you will become well fed and gain 15% movement speed while in Westfall for 15 min."):match("· (.+)$"))
			assert.equals("+5 Fishing", Short("Restores 1 health over 1 sec. If you spend at least 10 sec eating, you will become well fed and gain 5 Fishing Skill for 15 min."):match("· (.+)$"))
			assert.equals("+4 Int, -5 Sta", Short("Increases your Intellect by 4 and decreases your Stamina by 5 for 5 min."))
			assert.equals("+23-37 Health, -4 Spi", Short("Increases your health by 23 to 37, but decreases your spirit by 4 for 5 min."))
			assert.equals("+Sta/Spi", Short("Restores 1 health over 1 sec. If you spend at least 10 seconds eating you will become well fed and gain Stamina and Spirit for 15 min."):match("· (.+)$"))
			assert.equals("+6 MP5", Short("Restores 1 health over 1 sec. If you spend at least 10 seconds eating you will become refreshed and gain 6 Mana every 5 seconds for 15 min."):match("· (.+)$"))
			assert.equals("+20 AP, +23 SP, +44 Heal, +10 Sta", Short("Restores 1 health over 1 sec. If you spend at least 10 sec eating you will become Well Fed and gain 20 Attack Power, 23 Spell Damage, 44 Healing Power, and 10 Stamina for 45 min."):match("· (.+)$"))
		end)

		it("shows a proc with its duration", function()
			assert.equals("Belch flame at enemies struck in melee (10 min)", Short("Occasionally belch flame at enemies struck in melee for the next 10 min."))
		end)

		it("is nil when nothing is understood", function()
			assert.is_nil(Short("Cheesecake makes you happy."))
			assert.is_nil(Short("A typical alcoholic beverage."))
		end)
	end)

	describe("long", function()
		it("uses whole words", function()
			assert.equals("2451 health (82/s) · +25 Agility, +10 Stamina", Long(FILET))
			assert.equals("72 health (4/s) · +1 Agility · +5% experience", Long(WOLF))
			assert.equals("+15% movement speed in Westfall", Long("Restores 1 health over 1 sec. If you spend at least 10 sec eating, you will become well fed and gain 15% movement speed while in Westfall for 15 min."):match("· (.+)$"))
			assert.equals("+5 Fishing skill", Long("Restores 1 health over 1 sec. If you spend at least 10 sec eating, you will become well fed and gain 5 Fishing Skill for 15 min."):match("· (.+)$"))
		end)
	end)

	it("Full gives the text with client codes expanded", function()
		assert.equals(WOLF:gsub("|4Sec:Sec;", "Sec"), ns.EffectFormat.Full(ns.EffectParser.Parse(WOLF)))
	end)

	it("new labels change the text but not the parsed effect", function()
		local before = ns.EffectParser.Parse(FILET)
		ns.EffectParser.ClearCache()
		LABELS = ns.EffectFormat.LABELS
		LABELS.short.agility, LABELS.short.health = "AGI", "Health"
		local after = ns.EffectParser.Parse(FILET)
		assert.truthy(before ~= after)
		assert.same(before, after)
		assert.equals("2451 Health (82/s) · +25 AGI, +10 Sta", Short(FILET))
	end)
end)
