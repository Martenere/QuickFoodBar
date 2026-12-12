-- Time the effect parser and formatter on host Lua 5.1: lua5.1 scripts/bench-effect.lua [rounds]
-- Uses the texts of the rules and pinned specs' kind (client and Wowhead wordings).
package.path = "./?.lua;" .. package.path
local Addon = require("tests.helpers.addon")
local ns = Addon.Load(Addon.LogicFiles())

local TEXTS = {
	"Restores 2,451 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating you will become Well Fed and gain 25 Agility and 10 Stamina for 15 min.",
	"Serve a delicious feast that lasts for 3 min and serves up to 40 players.\n\n Food\nRestores 2,451 health over 30 sec.  Must remain seated while eating.  (5 |4Min:Min; Cooldown)",
	"Restores 1,673 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 22 Spell Damage for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)",
	"Restores 664 health over 24 sec.  Must remain seated while eating.",
	"Restores 3,525 mana over 30 sec.  Must remain seated while drinking.",
	"Occasionally belch flame at enemies struck in melee for the next 10 min.",
	"Restores 2,584 health and 4,240 mana over 30 sec.  Must remain seated while eating.  Usable only inside Arathi Basin.",
	"Restores 2% of your health per second for 25 sec.  Must remain seated while eating.",
	"Restores 875 to 1,125 health.",
	"Instantly heals 30 damage.  Also restores 57 mana over 10 sec.  Must remain seated while drinking.",
	"Restores 1,858 health over 27 sec.  Must remain seated while eating. Also increases your Strength by 10 for 10 min.",
	"Increases Stamina by 10 for 15 min and gets you drunk to boot.  Green means it's good!",
	"Restores 2452 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating you will become Well Fed and gain 20 Attack Power, 23 Spell Damage, 44 Healing Power, and 10 Stamina for 45 min.",
	"Increases your health by 23 to 37, but decreases your spirit by 4 for 5 min.",
	"Restores 874.8 health over 27 sec.  Must remain seated while eating.  If you spend at least 10 seconds eating you will become well fed and gain 12 Stamina and Spirit for 15 min.",
	"Cheesecake makes you happy.",
}

local rounds = tonumber(arg and arg[1]) or 2000

local function Time(label, fn)
	local start = os.clock()
	for _ = 1, rounds do fn() end
	local total = os.clock() - start
	print(string.format("%-28s %8.2f us per text", label, total / (rounds * #TEXTS) * 1e6))
end

Time("parse, no cache", function()
	ns.EffectParser.ClearCache()
	for _, text in ipairs(TEXTS) do ns.EffectParser.Parse(text) end
end)
Time("parse, cached", function()
	for _, text in ipairs(TEXTS) do ns.EffectParser.Parse(text) end
end)
Time("parse (cached) + short", function()
	for _, text in ipairs(TEXTS) do ns.Effect.Describe(ns.Effect.Parse(text), false) end
end)
