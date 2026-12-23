-- Russian labels for the list, with the keys of EffectFormat.LABELS. Restored amounts are in the genitive,
-- as they follow a number; a zone would need another case after "в", so it follows a colon.
local _, ns = ...

ns.EffectLanguages.RegisterLabels("ruRU", {
	short = {
		health = "ХП", mana = "маны", energy = "энергии", rage = "ярости",
		stamina = "Внс", spirit = "Дух", strength = "Сила", agility = "Лов", intellect = "Инт",
		attackPower = "Сила атаки", spellDamage = "СПД", healingPower = "Лечение", critChance = "Крит", hitChance = "Хит",
		defense = "Защ", armor = "Броня", movementSpeed = "Скор.", manaRegen = "МП5", healthRegen = "ХП5",
		statHealth = "ХП", skill = "", xp = "опыта",
	},
	long = {
		health = "здоровья", mana = "маны", energy = "энергии", rage = "ярости",
		stamina = "Выносливость", spirit = "Дух", strength = "Сила", agility = "Ловкость", intellect = "Интеллект",
		attackPower = "Сила атаки", spellDamage = "Урон от заклинаний", healingPower = "Магическое лечение", critChance = "Критический удар", hitChance = "Меткость",
		defense = "Защита", armor = "Броня", movementSpeed = "Скорость движения", manaRegen = "маны в 5 сек.", healthRegen = "здоровья в 5 сек.",
		statHealth = "здоровья", skill = "", xp = "опыта",
	},
	words = { sec = " с", min = " мин.", hour = " ч.", hours = " ч.", inZone = ": " },
	names = {
		Fishing = "Рыбная ловля", Herbalism = "Травничество", Westfall = "Западный Край", Hyjal = "Хиджал",
		["belch flame at enemies struck in melee"] = "Извержение пламени при ударах в ближнем бою",
	},
})
