-- Traditional Chinese labels for the list, with the keys of EffectFormat.LABELS.
local _, ns = ...

ns.EffectLanguages.RegisterLabels("zhTW", {
	short = {
		health = "生命", mana = "法力", energy = "能量", rage = "怒氣",
		stamina = "耐力", spirit = "精神", strength = "力量", agility = "敏捷", intellect = "智力",
		attackPower = "攻擊強度", spellDamage = "法傷", healingPower = "治療", critChance = "致命", hitChance = "命中",
		defense = "防禦", armor = "護甲", movementSpeed = "移動速度", manaRegen = "法力每5秒", healthRegen = "生命每5秒",
		statHealth = "生命", skill = "", xp = "經驗",
	},
	long = {
		health = "生命力", mana = "法力", energy = "能量", rage = "怒氣",
		stamina = "耐力", spirit = "精神", strength = "力量", agility = "敏捷", intellect = "智力",
		attackPower = "攻擊強度", spellDamage = "法術傷害", healingPower = "法術治療", critChance = "致命一擊", hitChance = "命中",
		defense = "防禦", armor = "護甲", movementSpeed = "移動速度", manaRegen = "每5秒法力恢復", healthRegen = "每5秒生命力恢復",
		statHealth = "生命力", skill = "", xp = "經驗值",
	},
	words = { sec = "秒", min = "分鐘", hour = "小時", hours = "小時", inZone = "：" },
	names = {
		Fishing = "釣魚", Herbalism = "草藥學", Westfall = "西部荒野", Hyjal = "海加爾",
		["belch flame at enemies struck in melee"] = "擊中敵人時可能噴出烈焰",
	},
})
