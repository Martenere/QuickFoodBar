-- Sample Use texts for the debug option "Debug: sample effect texts" (Options debugEffectTexts): the
-- list shows these instead of the bags, run through the real parser and formatter. Pure Lua: data only.
-- One plain item first, then the harder wordings. Texts are from the WoW Forever client export where
-- one exists, else from Wowhead (Forever or Classic Era). itemID gives the icon.
local _, ns = ...

ns.EffectSamples = {
	{ itemID = 4540, name = "Tough Hunk of Bread", text = "Restores 72 health over 18 sec.  Must remain seated while eating." },
	-- Client export
	{ itemID = 238641, name = "Specklefin Feast", text = "Serve a delicious feast that lasts for 3 min and serves up to 40 players.\n\n Food\nRestores 2,451 health over 30 sec.  Must remain seated while eating.  (5 |4Min:Min; Cooldown)" },
	{ itemID = 238638, name = "Filet o' Flank", text = "Restores 2,451 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating you will become Well Fed and gain 25 Agility and 10 Stamina for 15 min." },
	{ itemID = 6887, name = "Spotted Yellowtail", text = "Restores 1,673 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 22 Spell Damage for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)" },
	{ itemID = 5476, name = "Fillet of Frenzy", text = "Restores 294 health over 21 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 5 Fishing Skill for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)" },
	{ itemID = 13724, name = "Enriched Manna Biscuit", text = "Restores 2,584 health and 4,240 mana over 30 sec.  Must remain seated while eating." },
	{ itemID = 8766, name = "Morning Glory Dew", text = "Restores 3,525 mana over 30 sec.  Must remain seated while drinking." },
	{ itemID = 19696, name = "Harvest Bread", text = "Restores 2% of your health per second for 25 sec.  Must remain seated while eating." },
	{ itemID = 11951, name = "Whipper Root Tuber", text = "Restores 875 to 1,125 health." },
	{ itemID = 1401, name = "Green Tea Leaf", text = "Instantly heals 30 damage.  Also restores 57 mana over 10 sec.  Must remain seated while drinking." },
	{ itemID = 13810, name = "Blessed Sunfruit", text = "Restores 1,858 health over 27 sec.  Must remain seated while eating. Also increases your Strength by 10 for 10 min." },
	{ itemID = 18269, name = "Gordok Green Grog", text = "Increases Stamina by 10 for 15 min and gets you drunk to boot.  Green means it's good!" },
	{ itemID = 12217, name = "Dragonbreath Chili", text = "Occasionally belch flame at enemies struck in melee for the next 10 min." },
	{ itemID = 20062, name = "Arathi Basin Enriched Ration", text = "Restores 2,584 health and 4,240 mana over 30 sec.  Must remain seated while eating.  Usable only inside Arathi Basin." },
	-- Wowhead wordings not in the export
	{ itemID = 238639, name = "Sunrise Omelette", text = "Restores 2452 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating you will become Well Fed and gain 25 Spell Damage, 55 Healing Power, and 10 Stamina for 15 min." },
	{ itemID = 733, name = "Westfall Stew", text = "Restores 295 health over 21 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 15% movement speed while in Westfall for 15 min. Additionally, experience gained from kills is increased by 5%." },
	{ itemID = 13928, name = "Grilled Squid", text = "Restores 1673 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 1% Critical Strike chance for 15 min. Additionally, experience gained from kills is increased by 5%." },
	{ itemID = 20516, name = "Bobbing Apple", text = "Restores 2% of your health per second for 24 sec.  Must remain seated while eating.  If you spend at least 10 seconds eating you will become well fed and gain Stamina and Spirit for 15 min." },
	{ itemID = 23176, name = "Fizzy Energy Drink", text = "Restores 808 health and 1212 mana over 21 sec.  Must remain seated while eating.  If you spend at least 10 seconds eating you will become refreshed and gain 6 Mana every 5 seconds for 15 min." },
	{ itemID = 11952, name = "Night Dragon's Breath", text = "Restores 394 to 456 mana and 492 to 570 health. (2 Min Cooldown)" },
	{ itemID = 21215, name = "Graccu's Mince Meat Fruitcake", text = "Restores 5% of your health and mana per second for 20 sec.  Must remain seated while eating.  You should also probably like the taste of fruitcake." },
	{ itemID = 7676, name = "Thistle Tea", text = "Instantly restores 100 energy. (5 Min Cooldown)" },
	{ itemID = 5342, name = "Raptor Punch", text = "Increases your Intellect by 4 and decreases your Stamina by 5 for 5 min." },
	{ itemID = 4953, name = "Trogg Brew", text = "Increases your health by 23 to 37, but decreases your spirit by 4 for 5 min." },
	{ itemID = 23715, name = "Permanent Lung Juice Cocktail", text = "Increases Stamina by 25 when consumed." },
	{ itemID = 4544, name = "Mulgore Spice Bread (Era)", text = "Restores 874.8 health over 27 sec.  Must remain seated while eating." },
	{ itemID = 287416, name = "Truskis' Cheesecake Slice", text = "Cheesecake makes you happy." },
	-- Partly loaded (as seen on the client): these rows should show no effect text.
	{ itemID = 238638, name = "Filet o' Flank (loading)", text = "Restores 2,451 health over 30 sec.  Must remain seated while eating. " },
	{ itemID = 6887, name = "Spotted Yellowtail (loading)", text = " If you spend at least 10 sec eating, you will become well fed and gain 22 Spell Damage for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)" },
}
