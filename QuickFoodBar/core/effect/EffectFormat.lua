-- Parsed food effect (EffectParser) -> text for the list. Pure Lua: no WoW API. Presentation only:
-- labels live here and nowhere else, so changing them never changes parsing.
local _, ns = ...

local Format = {}
ns.EffectFormat = Format

Format.LABELS = {
	short = {
		health = "HP", mana = "MP", energy = "Energy", rage = "Rage",
		stamina = "Sta", spirit = "Spi", strength = "Str", agility = "Agi", intellect = "Int",
		attackPower = "AP", spellDamage = "SP", healingPower = "Heal", critChance = "Crit", hitChance = "Hit",
		defense = "Def", armor = "Armor", movementSpeed = "Speed", manaRegen = "MP5", healthRegen = "HP5", statHealth = "Health",
		skill = "", xp = "XP",
	},
	long = {
		health = "health", mana = "mana", energy = "energy", rage = "rage",
		stamina = "Stamina", spirit = "Spirit", strength = "Strength", agility = "Agility", intellect = "Intellect",
		attackPower = "Attack Power", spellDamage = "Spell Damage", healingPower = "Healing Power",
		critChance = "critical strike chance", hitChance = "chance to hit", defense = "Defense", armor = "Armor",
		movementSpeed = "movement speed", manaRegen = "mana per 5 sec", healthRegen = "health per 5 sec",
		statHealth = "health", skill = " skill", xp = "experience",
	},
}

local function Round(value)
	return tostring(math.floor(value + 0.5))
end

-- 600 -> "10 min", 3600 -> "1 hour", 25 -> "25 sec".
local function Duration(seconds)
	if seconds >= 3600 and seconds % 3600 == 0 then
		local hours = seconds / 3600
		return hours .. (hours == 1 and " hour" or " hours")
	end
	if seconds >= 60 and seconds % 60 == 0 then return (seconds / 60) .. " min" end
	return Round(seconds) .. " sec"
end

-- "875 HP (32/s)", "875-1125 HP", "30 HP", "50% HP (2%/s)", "100% HP (5%/s)".
local function Restore(restore, labels)
	local label, seconds = labels[restore.resource], restore.seconds
	if restore.percent then
		local total, rate = restore.percent, nil
		if restore.timing == "per_second" then
			total, rate = restore.percent * (seconds or 1), restore.percent
		elseif seconds and seconds > 0 then
			rate = restore.percent / seconds
		end
		local text = Round(total) .. "% " .. label
		if rate and restore.timing ~= "instant" then text = text .. " (" .. Round(rate) .. "%/s)" end
		return text
	end
	if restore.max then return Round(restore.amount) .. "-" .. Round(restore.max) .. " " .. label end
	local text = Round(restore.amount) .. " " .. label
	if restore.timing == "over" and seconds and seconds > 0 then
		text = text .. " (" .. Round(restore.amount / seconds) .. "/s)"
	end
	return text
end

local function StatLabel(buff, labels)
	if buff.stat == "skill" then return buff.skill .. labels.skill end
	if buff.stat == "health" then return labels.statHealth end
	return labels[buff.stat] or buff.stat
end

-- One group: "+12 Sta/Spi", "-5 Sta", "+1% Crit", "+15% Speed (Westfall)", "+Sta/Spi".
local function Group(buffs, first, last, labels, style)
	local head = buffs[first]
	local text = head.sign < 0 and "-" or "+"
	if head.amount then
		text = text .. Round(head.amount)
		if head.max then text = text .. "-" .. Round(head.max) end
		if head.unit == "percent" then text = text .. "%" end
		text = text .. " "
	end
	local names = {}
	for i = first, last do names[#names + 1] = StatLabel(buffs[i], labels) end
	text = text .. table.concat(names, "/")
	if head.zone then
		text = text .. (style == "long" and (" in " .. head.zone) or (" (" .. head.zone .. ")"))
	end
	return text
end

local function Buffs(buffs, labels, style)
	local groups = {}
	local first = 1
	for i = 1, #buffs do
		if i == #buffs or buffs[i + 1].group ~= buffs[i].group then
			groups[#groups + 1] = Group(buffs, first, i, labels, style)
			first = i + 1
		end
	end
	return table.concat(groups, ", ")
end

local function Proc(proc)
	return proc.action:sub(1, 1):upper() .. proc.action:sub(2) .. " (" .. Duration(proc.seconds) .. ")"
end

-- Summary of the effect: "875 HP (32/s) · +25 Agi, +10 Sta · +5% XP". style: "short" (default) or
-- "long" ("875 health (32/s) · +25 Agility, +10 Stamina · +5% experience"). nil when the effect has
-- no restore, buff, experience bonus or proc (only text no rule understood).
function Format.Summary(effect, style)
	local labels = Format.LABELS[style or "short"]
	local parts = {}
	for _, restore in ipairs(effect.restores) do parts[#parts + 1] = Restore(restore, labels) end
	if #effect.buffs > 0 then parts[#parts + 1] = Buffs(effect.buffs, labels, style) end
	if effect.xp then parts[#parts + 1] = "+" .. Round(effect.xp.percent) .. "% " .. labels.xp end
	for _, proc in ipairs(effect.procs) do parts[#parts + 1] = Proc(proc) end
	if #parts == 0 then return nil end
	return table.concat(parts, " · ")
end

-- The whole effect text as the client shows it (codes like "|4Sec:Sec;" expanded).
function Format.Full(effect)
	return effect.text
end
