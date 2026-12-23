-- Korean labels for the list, with the keys of EffectFormat.LABELS.
local _, ns = ...

ns.EffectLanguages.RegisterLabels("koKR", {
	short = {
		health = "생명력", mana = "마나", energy = "기력", rage = "분노",
		stamina = "체력", spirit = "정신력", strength = "힘", agility = "민첩", intellect = "지능",
		attackPower = "전투력", spellDamage = "주문력", healingPower = "치유량", critChance = "크리", hitChance = "적중",
		defense = "방숙", armor = "방어도", movementSpeed = "이속", manaRegen = "마나/5초", healthRegen = "생명력/5초",
		statHealth = "생명력", skill = "", xp = "경험치",
	},
	long = {
		health = "생명력", mana = "마나", energy = "기력", rage = "분노",
		stamina = "체력", spirit = "정신력", strength = "힘", agility = "민첩성", intellect = "지능",
		attackPower = "전투력", spellDamage = "주문 공격력", healingPower = "주문 치유", critChance = "치명타 및 극대화", hitChance = "적중",
		defense = "방어 숙련", armor = "방어도", movementSpeed = "이동 속도", manaRegen = "마나/5초", healthRegen = "생명력/5초",
		statHealth = "생명력", skill = "", xp = "경험치",
	},
	words = { sec = "초", min = "분", hour = "시간", hours = "시간", inZone = ": " },
	names = {
		Fishing = "낚시", Herbalism = "약초채집", Westfall = "서부 몰락지대", Hyjal = "하이잘",
		["belch flame at enemies struck in melee"] = "근접 공격을 받으면 화염을 내뿜음",
	},
})
