-- Portuguese (Brazil) labels for the list, with the keys of EffectFormat.LABELS.
local _, ns = ...

ns.EffectLanguages.RegisterLabels("ptBR", {
	short = {
		health = "HP", mana = "Mana", energy = "Energia", rage = "Raiva",
		stamina = "Vig", spirit = "Esp", strength = "For", agility = "Agi", intellect = "Int",
		attackPower = "Poder de ataque", spellDamage = "Dano mágico", healingPower = "Cura", critChance = "Crit", hitChance = "Acerto",
		defense = "Def", armor = "Armadura", movementSpeed = "Vel", manaRegen = "Mana/5 s", healthRegen = "HP/5 s",
		statHealth = "HP", skill = "", xp = "XP",
	},
	long = {
		health = "vida", mana = "mana", energy = "energia", rage = "raiva",
		stamina = "Vigor", spirit = "Espírito", strength = "Força", agility = "Agilidade", intellect = "Intelecto",
		attackPower = "Poder de ataque", spellDamage = "Dano mágico", healingPower = "Cura por feitiço", critChance = "Acerto crítico", hitChance = "Acerto",
		defense = "Defesa", armor = "Armadura", movementSpeed = "velocidade de movimento", manaRegen = "mana a cada 5 s", healthRegen = "vida a cada 5 s",
		statHealth = "vida", skill = "", xp = "experiência",
	},
	words = { sec = " s", min = " min", hour = " h", hours = " h", inZone = " em " },
	names = {
		Fishing = "Pesca", Herbalism = "Herborismo", Westfall = "Cerro Oeste", Hyjal = "Hyjal",
		["belch flame at enemies struck in melee"] = "Arrota fogo contra inimigos em combate corpo a corpo",
	},
})
