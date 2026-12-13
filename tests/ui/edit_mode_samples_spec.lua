-- The Edit Mode samples show what the list shows for the same items: their Use texts as exported
-- from the WoW Forever client, run through the parser and the formatter.
local Addon = require("tests.helpers.addon")

local CLIENT_TEXTS = {
	[12217] = "Occasionally belch flame at enemies struck in melee for the next 10 min.",
	[8766] = "Restores 3,525 mana over 30 sec.  Must remain seated while drinking.",
	[8952] = "Restores 2,584 health over 30 sec.  Must remain seated while eating.",
	[2680] = "Restores 72 health over 18 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 1 Agility for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)",
	[159] = "Restores 191 mana over 18 sec.  Must remain seated while drinking.",
	[4540] = "Restores 72 health over 18 sec.  Must remain seated while eating.",
}

describe("EditModeAnchor.SAMPLES", function()
	local ns = Addon.Load({ "core/EffectLex.lua", "core/EffectRules.lua", "core/EffectParser.lua", "core/EffectFormat.lua",
		"core/Effect.lua", "core/Groups.lua", "ui/EditModeAnchor.lua" })

	it("match the list's text, colour and tab for the client texts", function()
		assert.equals(6, #ns.EditModeAnchor.SAMPLES)
		for _, sample in ipairs(ns.EditModeAnchor.SAMPLES) do
			local effect = ns.Effect.Parse(CLIENT_TEXTS[sample.itemID])
			assert.equals(ns.Effect.Describe(effect, false), sample.detail)
			assert.equals(ns.Effect.HasBonus(effect), sample.bonus or false)
			assert.equals(ns.Effect.Resource(effect), sample.resource)
			assert.equals(ns.Groups.Kind(effect), sample.kind)
		end
	end)
end)
