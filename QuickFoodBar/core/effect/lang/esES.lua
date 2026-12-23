-- Spanish labels for the list (Spain and Latin America), with the keys of EffectFormat.LABELS. Names
-- are the client's own, zones shortened.
local _, ns = ...

local function Labels(intellect, herbalism)
	return {
		short = {
			health = "Salud", mana = "Maná", energy = "Energía", rage = "Ira",
			stamina = "Agu", spirit = "Esp", strength = "Fue", agility = "Agi", intellect = "Int",
			attackPower = "PA", spellDamage = "Daño hech.", healingPower = "Sanación", critChance = "Crít", hitChance = "Golpe",
			defense = "Def", armor = "Arm", movementSpeed = "Vel", manaRegen = "Maná/5 s", healthRegen = "Salud/5 s",
			statHealth = "Salud", skill = "", xp = "PE",
		},
		long = {
			health = "salud", mana = "maná", energy = "energía", rage = "ira",
			stamina = "Aguante", spirit = "Espíritu", strength = "Fuerza", agility = "Agilidad", intellect = intellect,
			attackPower = "Poder de ataque", spellDamage = "Daño con hechizos", healingPower = "Sanación con hechizos",
			critChance = "Golpe crítico", hitChance = "Golpe", defense = "Defensa", armor = "Armadura",
			movementSpeed = "velocidad de movimiento", manaRegen = "maná cada 5 s", healthRegen = "salud cada 5 s",
			statHealth = "salud", skill = "", xp = "experiencia",
		},
		words = { sec = " s", min = " min", hour = " h", hours = " h", inZone = " en " },
		names = {
			Fishing = "Pesca", Herbalism = herbalism, Westfall = "Poniente", Hyjal = "Hyjal",
			["belch flame at enemies struck in melee"] = "Escupe llamas a los enemigos en combate cuerpo a cuerpo",
		},
	}
end

ns.EffectLanguages.RegisterLabels("esES", Labels("Inteligencia", "Botánica"))
ns.EffectLanguages.RegisterLabels("esMX", Labels("Intelecto", "Herboristería"))
