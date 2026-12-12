-- PINNED: the parsed effect of every Use text exported from the WoW Forever client (1.60.1, interface
-- 16001), and of the partly loaded texts seen while item data loaded. Change only when the user asks.
-- The fixtures live here, so editing shared helpers cannot change what this file pins.
--
-- Texts are as Items.EffectText returns them (the "Use: " prefix removed, client codes kept). Three
-- texts marked "(rebuilt)" were exported shortened ("..."); they are rebuilt from the template the
-- export names, with the stated stat and amounts. Display text is not pinned here: labels may change.
local Addon = require("tests.helpers.addon")

-- Loaded texts. Every field of the parsed effect but `text` is pinned; empty lists are left out.
local CLIENT = {
	{
		id = 238638, name = "Filet o' Flank",
		text = "Restores 2,451 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating you will become Well Fed and gain 25 Agility and 10 Stamina for 15 min.",
		restores = { { resource = "health", amount = 2451, timing = "over", seconds = 30 } },
		buffs = {
			{ stat = "agility", amount = 25, unit = "flat", sign = 1, seconds = 900, trigger = "well_fed", group = 1 },
			{ stat = "stamina", amount = 10, unit = "flat", sign = 1, seconds = 900, trigger = "well_fed", group = 2 },
		},
		seated = "eating",
	},
	{
		id = 238641, name = "Specklefin Feast",
		text = "Serve a delicious feast that lasts for 3 min and serves up to 40 players.\n\n Food\nRestores 2,451 health over 30 sec.  Must remain seated while eating.  (5 |4Min:Min; Cooldown)",
		restores = { { resource = "health", amount = 2451, timing = "over", seconds = 30 } },
		seated = "eating",
		cooldown = 300,
		feast = { seconds = 180, players = 40 },
	},
	{
		id = 6887, name = "Spotted Yellowtail",
		text = "Restores 1,673 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 22 Spell Damage for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)",
		restores = { { resource = "health", amount = 1673, timing = "over", seconds = 30 } },
		buffs = { { stat = "spellDamage", amount = 22, unit = "flat", sign = 1, seconds = 900, trigger = "well_fed", group = 1 } },
		xp = { percent = 5, source = "kills" },
		seated = "eating",
		cooldown = 1,
	},
	{
		id = 422, name = "Dwarven Mild (also 3770 Mutton Chop)",
		text = "Restores 664 health over 24 sec.  Must remain seated while eating.",
		restores = { { resource = "health", amount = 664, timing = "over", seconds = 24 } },
		seated = "eating",
	},
	{
		id = 5472, name = "Kaldorei Spider Kabob",
		text = "Restores 72 health over 18 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 1 Stamina for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)",
		restores = { { resource = "health", amount = 72, timing = "over", seconds = 18 } },
		buffs = { { stat = "stamina", amount = 1, unit = "flat", sign = 1, seconds = 900, trigger = "well_fed", group = 1 } },
		xp = { percent = 5, source = "kills" },
		seated = "eating",
		cooldown = 1,
	},
	{
		id = 4537, name = "Tel'Abim Banana",
		text = "Restores 294 health over 21 sec.  Must remain seated while eating.",
		restores = { { resource = "health", amount = 294, timing = "over", seconds = 21 } },
		seated = "eating",
	},
	{
		id = 5476, name = "Fillet of Frenzy (rebuilt)",
		text = "Restores 294 health over 21 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 5 Fishing Skill for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)",
		restores = { { resource = "health", amount = 294, timing = "over", seconds = 21 } },
		buffs = { { stat = "skill", skill = "Fishing", amount = 5, unit = "flat", sign = 1, seconds = 900, trigger = "well_fed", group = 1 } },
		xp = { percent = 5, source = "kills" },
		seated = "eating",
		cooldown = 1,
	},
	{
		id = 3220, name = "Blood Sausage (rebuilt)",
		text = "Restores 294 health over 21 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 3 Strength for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)",
		restores = { { resource = "health", amount = 294, timing = "over", seconds = 21 } },
		buffs = { { stat = "strength", amount = 3, unit = "flat", sign = 1, seconds = 900, trigger = "well_fed", group = 1 } },
		xp = { percent = 5, source = "kills" },
		seated = "eating",
		cooldown = 1,
	},
	{
		id = 159, name = "Refreshing Spring Water",
		text = "Restores 191 mana over 18 sec.  Must remain seated while drinking.",
		restores = { { resource = "mana", amount = 191, timing = "over", seconds = 18 } },
		seated = "drinking",
	},
	{
		id = 1179, name = "Ice Cold Milk",
		text = "Restores 546 mana over 21 sec.  Must remain seated while drinking.",
		restores = { { resource = "mana", amount = 546, timing = "over", seconds = 21 } },
		seated = "drinking",
	},
	{
		id = 4540, name = "Tough Hunk of Bread",
		text = "Restores 72 health over 18 sec.  Must remain seated while eating.",
		restores = { { resource = "health", amount = 72, timing = "over", seconds = 18 } },
		seated = "eating",
	},
	{
		id = 8766, name = "Morning Glory Dew",
		text = "Restores 3,525 mana over 30 sec.  Must remain seated while drinking.",
		restores = { { resource = "mana", amount = 3525, timing = "over", seconds = 30 } },
		seated = "drinking",
	},
	{
		id = 287964, name = "Morning Glory Dew (Binds to Account)",
		text = "Restores 2,821 mana over 30 sec.  Must remain seated while drinking.",
		restores = { { resource = "mana", amount = 2821, timing = "over", seconds = 30 } },
		seated = "drinking",
	},
	{
		id = 8952, name = "Roasted Quail",
		text = "Restores 2,584 health over 30 sec.  Must remain seated while eating.",
		restores = { { resource = "health", amount = 2584, timing = "over", seconds = 30 } },
		seated = "eating",
	},
	{
		id = 2680, name = "Spiced Wolf Meat (rebuilt)",
		text = "Restores 72 health over 18 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 1 Agility for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)",
		restores = { { resource = "health", amount = 72, timing = "over", seconds = 18 } },
		buffs = { { stat = "agility", amount = 1, unit = "flat", sign = 1, seconds = 900, trigger = "well_fed", group = 1 } },
		xp = { percent = 5, source = "kills" },
		seated = "eating",
		cooldown = 1,
	},
	{
		id = 12217, name = "Dragonbreath Chili",
		text = "Occasionally belch flame at enemies struck in melee for the next 10 min.",
		procs = { { seconds = 600, action = "belch flame at enemies struck in melee" } },
	},
	{
		id = 13724, name = "Enriched Manna Biscuit",
		text = "Restores 2,584 health and 4,240 mana over 30 sec.  Must remain seated while eating.",
		restores = {
			{ resource = "health", amount = 2584, timing = "over", seconds = 30 },
			{ resource = "mana", amount = 4240, timing = "over", seconds = 30 },
		},
		seated = "eating",
	},
	{
		id = 19696, name = "Harvest Bread",
		text = "Restores 2% of your health per second for 25 sec.  Must remain seated while eating.",
		restores = { { resource = "health", percent = 2, timing = "per_second", seconds = 25 } },
		seated = "eating",
	},
	{
		id = 11951, name = "Whipper Root Tuber",
		text = "Restores 875 to 1,125 health.",
		restores = { { resource = "health", amount = 875, max = 1125, timing = "instant" } },
	},
	{
		id = 1401, name = "Green Tea Leaf",
		text = "Instantly heals 30 damage.  Also restores 57 mana over 10 sec.  Must remain seated while drinking.",
		restores = {
			{ resource = "health", amount = 30, timing = "instant" },
			{ resource = "mana", amount = 57, timing = "over", seconds = 10 },
		},
		seated = "drinking",
	},
	{
		id = 13810, name = "Blessed Sunfruit",
		text = "Restores 1,858 health over 27 sec.  Must remain seated while eating. Also increases your Strength by 10 for 10 min.",
		restores = { { resource = "health", amount = 1858, timing = "over", seconds = 27 } },
		buffs = { { stat = "strength", amount = 10, unit = "flat", sign = 1, seconds = 600, trigger = "use", group = 1 } },
		seated = "eating",
	},
	{
		id = 18269, name = "Gordok Green Grog",
		text = "Increases Stamina by 10 for 15 min and gets you drunk to boot.  Green means it's good!",
		buffs = { { stat = "stamina", amount = 10, unit = "flat", sign = 1, seconds = 900, trigger = "use", group = 1 } },
		drunk = true,
		other = { "Green means it's good!" },
	},
	{
		id = 20062, name = "Arathi Basin Enriched Ration",
		text = "Restores 2,584 health and 4,240 mana over 30 sec.  Must remain seated while eating.  Usable only inside Arathi Basin.",
		restores = {
			{ resource = "health", amount = 2584, timing = "over", seconds = 30 },
			{ resource = "mana", amount = 4240, timing = "over", seconds = 30 },
		},
		seated = "eating",
		usableIn = "Arathi Basin",
	},
}

-- Partly loaded texts: pinned with the reason they are flagged.
local PARTIAL = {
	{
		id = 6887, name = "Spotted Yellowtail, restore part empty (as Items.EffectText returns it)",
		text = " If you spend at least 10 sec eating, you will become well fed and gain 22 Spell Damage for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)",
		buffs = { { stat = "spellDamage", amount = 22, unit = "flat", sign = 1, seconds = 900, trigger = "well_fed", group = 1 } },
		xp = { percent = 5, source = "kills" },
		cooldown = 1,
		partial = "leading-space",
	},
	{
		id = 6887, name = "Spotted Yellowtail, restore part empty, leading space stripped",
		text = "If you spend at least 10 sec eating, you will become well fed and gain 22 Spell Damage for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)",
		buffs = { { stat = "spellDamage", amount = 22, unit = "flat", sign = 1, seconds = 900, trigger = "well_fed", group = 1 } },
		xp = { percent = 5, source = "kills" },
		cooldown = 1,
		partial = "missing-restore",
	},
	{
		id = 238638, name = "Filet o' Flank, buff part empty",
		text = "Restores 2,451 health over 30 sec.  Must remain seated while eating. ",
		restores = { { resource = "health", amount = 2451, timing = "over", seconds = 30 } },
		seated = "eating",
		partial = "trailing-space",
	},
	{
		id = 238641, name = "Specklefin Feast, restore line empty",
		text = "Serve a delicious feast that lasts for 3 min and serves up to 40 players.\n\n Food\n (5 |4Min:Min; Cooldown)",
		cooldown = 300,
		feast = { seconds = 180, players = 40 },
		partial = "missing-restore",
	},
}

local LISTS = { "restores", "buffs", "procs", "other" }

local function Expected(fixture)
	local out = {}
	for k, v in pairs(fixture) do
		if k ~= "id" and k ~= "name" and k ~= "text" then out[k] = v end
	end
	for _, k in ipairs(LISTS) do out[k] = out[k] or {} end
	return out
end

local function Pinned(effect)
	local out = {}
	for k, v in pairs(effect) do
		if k ~= "text" then out[k] = v end
	end
	return out
end

describe("effect texts from the client", function()
	local Parser = Addon.Load({ "core/EffectLex.lua", "core/EffectRules.lua", "core/EffectParser.lua" }).EffectParser

	for _, fixture in ipairs(CLIENT) do
		it(fixture.id .. " " .. fixture.name, function()
			local effect = Parser.Parse(fixture.text)
			assert.same(Expected(fixture), Pinned(effect))
			assert.is_nil(effect.partial)
		end)
	end

	for _, fixture in ipairs(PARTIAL) do
		it("partly loaded: " .. fixture.id .. " " .. fixture.name, function()
			assert.same(Expected(fixture), Pinned(Parser.Parse(fixture.text)))
		end)
	end

	it("no loaded text has text no rule understood, except flavour", function()
		for _, fixture in ipairs(CLIENT) do
			local other = Parser.Parse(fixture.text).other
			assert.truthy(#other == 0 or fixture.id == 18269, fixture.id .. ": " .. table.concat(other, " | "))
		end
	end)
end)
