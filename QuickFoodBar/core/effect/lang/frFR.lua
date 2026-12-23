-- French labels for the list, with the keys of EffectFormat.LABELS.
local _, ns = ...

ns.EffectLanguages.RegisterLabels("frFR", {
	short = {
		health = "PV", mana = "Mana", energy = "Énergie", rage = "Rage",
		stamina = "End", spirit = "Esp", strength = "For", agility = "Agi", intellect = "Int",
		attackPower = "PA", spellDamage = "Dég. sorts", healingPower = "Soins", critChance = "Crit", hitChance = "Toucher",
		defense = "Déf", armor = "Armure", movementSpeed = "Vitesse", manaRegen = "MP5", healthRegen = "HP5",
		statHealth = "PV", skill = "", xp = "PX",
	},
	long = {
		health = "points de vie", mana = "mana", energy = "énergie", rage = "rage",
		stamina = "Endurance", spirit = "Esprit", strength = "Force", agility = "Agilité", intellect = "Intelligence",
		attackPower = "Puissance d'attaque", spellDamage = "Dégâts des sorts", healingPower = "Soins des sorts", critChance = "Coup critique", hitChance = "Toucher",
		defense = "Défense", armor = "Armure", movementSpeed = "vitesse de déplacement", manaRegen = "mana toutes les 5 s", healthRegen = "points de vie toutes les 5 s",
		statHealth = "points de vie", skill = "", xp = "expérience",
	},
	words = { sec = " s", min = " min", hour = " h", hours = " h", inZone = " à " },
	names = {
		Fishing = "Pêche", Herbalism = "Herboristerie", Westfall = "Westfall", Hyjal = "Hyjal",
		["belch flame at enemies struck in melee"] = "Enflamme les ennemis frappés en mêlée",
	},
})
