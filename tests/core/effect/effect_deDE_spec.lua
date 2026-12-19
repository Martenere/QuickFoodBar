local Addon = require("tests.helpers.addon")

-- German client texts that the food harvest (and so the parity spec) does not cover: feasts, drinks
-- and potions with other wordings, and texts the client still has partly in English. Taken from the
-- German client (1.60.1).
describe("deDE effect texts", function()
	local ns
	before_each(function()
		ns = Addon.Load({ "EffectLex", "enUS", "deDE", "EffectRules", "EffectParser", "EffectFormat", "Effect" })
		ns.EffectParser.SetLocale("deDE")
	end)

	local function Parse(text)
		local effect = ns.Effect.Parse(text)
		assert.is_nil(effect.partial)
		return effect
	end

	local function Buff(effect, stat)
		for _, buff in ipairs(effect.buffs) do
			if buff.stat == stat then return buff end
		end
	end

	it("reads a feast: its time and players, the title line and the buffs", function()
		local effect = Parse("Serviert ein vorzügliches Festmahl, das 3 Min. lang bestehen bleibt und bis zu 40 Spielercharaktere verköstigen kann.\r\n\r\n|T134062:24|t |cffffffffEssen|r\r\nStellt im Verlauf von 30 Sek. 2.451 Gesundheit wieder her. Ihr müsst beim Essen sitzen bleiben. Wenn Ihr mindestens 10 Sek. mit Essen verbringt, werdet Ihr satt und erhaltet 45 Min. lang 20 Angriffskraft, 23 Zauberschaden, 44 Heilkraft und 10 Ausdauer. (5 |4Min.:Min.; Abklingzeit)")
		assert.same({ seconds = 180, players = 40 }, effect.feast)
		assert.equals(0, #effect.other)
		assert.equals(2451, effect.restores[1].amount)
		assert.equals(4, #effect.buffs)
		assert.equals(2700, Buff(effect, "stamina").seconds)
		assert.equals(300, effect.cooldown)
	end)

	it("reads a stat change for a time that gets you drunk, and keeps the flavour text", function()
		local effect = Parse("Erhöht Eure Ausdauer für 15 Min. um 10 und füllt Euch bis oben hin ab! Grün ist gut für Euch!")
		assert.is_true(effect.drunk)
		assert.equals(10, Buff(effect, "stamina").amount)
		assert.equals(900, Buff(effect, "stamina").seconds)
		assert.equals(1, #effect.other)
	end)

	it("reads a range that goes up and a stat that goes down", function()
		local effect = Parse("Erhöht Eure Gesundheit um 23 bis 37, verringert jedoch Eure Willenskraft 5 Min. lang um 4.")
		local health, spirit = Buff(effect, "health"), Buff(effect, "spirit")
		assert.same({ 23, 37, 1, 300 }, { health.amount, health.max, health.sign, health.seconds })
		assert.same({ 4, -1, 300 }, { spirit.amount, spirit.sign, spirit.seconds })
	end)

	it("reads a stat for good", function()
		local effect = Parse("Erhöht bei Verzehr die Ausdauer um 25.")
		assert.equals(25, Buff(effect, "stamina").amount)
		assert.is_true(Buff(effect, "stamina").permanent)
	end)

	it("reads ranges of two resources and where an item can be used", function()
		local ranges = Parse("Stellt 394 bis 456 Punkt(e) Mana und 492 bis 570 Punkt(e) Gesundheit wieder her.")
		assert.same({ "mana", 394, 456 }, { ranges.restores[1].resource, ranges.restores[1].amount, ranges.restores[1].max })
		assert.same({ "health", 492, 570 }, { ranges.restores[2].resource, ranges.restores[2].amount, ranges.restores[2].max })
		local zone = Parse("Stellt im Verlauf von 30 Sek. 2.584 Punkt(e) Gesundheit und 4.240 Punkt(e) Mana wieder her. Ihr müsst beim Essen sitzen bleiben. Nur im Arathibecken benutzbar.")
		assert.equals("Arathibecken", zone.usableIn)
		assert.equals(2, #zone.restores)
	end)

	it("reads a text the client still has in English, with German numbers and units", function()
		local effect = Parse("Restores 807 health and 1.211 mana over 21 Sek..  Must remain seated while eating.  If you spend at least 10 seconds eating you will become refreshed and gain 6 Mana every 5 seconds for 15 Min.. (1 |4Sek.:Sek.; Abklingzeit)")
		assert.same({ 807, 1211 }, { effect.restores[1].amount, effect.restores[2].amount })
		assert.equals(21, effect.restores[1].seconds)
		assert.equals("eating", effect.seated)
		assert.equals(6, Buff(effect, "manaRegen").amount)
		assert.equals(900, Buff(effect, "manaRegen").seconds)
		assert.equals(1, effect.cooldown)
		assert.equals(0, #effect.other)
	end)
end)
