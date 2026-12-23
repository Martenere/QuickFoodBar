-- Simplified Chinese labels for the list, with the keys of EffectFormat.LABELS.
local _, ns = ...

ns.EffectLanguages.RegisterLabels("zhCN", {
	short = {
		health = "生命", mana = "法力", energy = "能量", rage = "怒气",
		stamina = "耐力", spirit = "精神", strength = "力量", agility = "敏捷", intellect = "智力",
		attackPower = "AP", spellDamage = "法伤", healingPower = "治疗", critChance = "暴击", hitChance = "命中",
		defense = "防御", armor = "护甲", movementSpeed = "移动速度", manaRegen = "每5秒回蓝", healthRegen = "每5秒回血",
		statHealth = "生命", skill = "", xp = "经验",
	},
	long = {
		health = "生命值", mana = "法力值", energy = "能量", rage = "怒气",
		stamina = "耐力", spirit = "精神", strength = "力量", agility = "敏捷", intellect = "智力",
		attackPower = "攻击强度", spellDamage = "法术伤害", healingPower = "法术治疗", critChance = "爆击", hitChance = "命中",
		defense = "防御", armor = "护甲", movementSpeed = "移动速度", manaRegen = "每5秒恢复法力值", healthRegen = "每5秒恢复生命值",
		statHealth = "生命值", skill = "", xp = "经验值",
	},
	words = { sec = "秒", min = "分钟", hour = "小时", hours = "小时", inZone = "：" },
	names = {
		Fishing = "钓鱼", Herbalism = "草药学", Westfall = "西部荒野", Hyjal = "海加尔",
		["belch flame at enemies struck in melee"] = "击中敌人时可能喷出烈焰",
	},
})
