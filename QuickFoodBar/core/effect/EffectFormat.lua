-- Parsed food effect (EffectParser) -> text for the list. Pure Lua: no WoW API. Presentation only:
-- labels never change parsing. LABELS are the reference (English) labels; a language pack may
-- register its own (EffectLanguages.RegisterLabels in lang/<locale>.lua), and Format.SetLocale picks
-- them, with the reference label for any key a language leaves out.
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
	-- The free words of the effect table (EffectData), which are English: skills, zones, proc actions.
	names = {
		Fishing = "Fishing", Herbalism = "Herbalism", Westfall = "Westfall", Hyjal = "Hyjal",
		["belch flame at enemies struck in melee"] = "belch flame at enemies struck in melee",
	},
	-- Durations (of procs) and the zone of a buff in the long style.
	words = { sec = " sec", min = " min", hour = " hour", hours = " hours", inZone = " in " },
}

local current = Format.LABELS -- the labels in use
local names = Format.LABELS.names -- the language's own names

-- Use the labels of `locale` (the reference labels when the language has none).
function Format.SetLocale(locale)
	local own = ns.EffectLanguages.labels[locale]
	names = own and own.names or locale == ns.EffectLanguages.DEFAULT and Format.LABELS.names or {}
	if not own then
		current = Format.LABELS
		return
	end
	current = {}
	for style, reference in pairs(Format.LABELS) do
		current[style] = setmetatable({}, { __index = function(_, key)
			local value = own[style] and own[style][key]
			if value == nil then value = reference[key] end
			return value
		end })
	end
end

-- A free word in the language in use. Words from a language's own texts have no entry and stay.
local function Name(word)
	return current.names[word] or word
end

local function Round(value)
	return tostring(math.floor(value + 0.5))
end

-- 600 -> "10 min", 3600 -> "1 hour", 25 -> "25 sec".
local function Duration(seconds)
	local words = current.words
	if seconds >= 3600 and seconds % 3600 == 0 then
		local hours = seconds / 3600
		return hours .. (hours == 1 and words.hour or words.hours)
	end
	if seconds >= 60 and seconds % 60 == 0 then return (seconds / 60) .. words.min end
	return Round(seconds) .. words.sec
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
	if buff.stat == "skill" then return Name(buff.skill) .. labels.skill end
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
		text = text .. (style == "long" and (current.words.inZone .. Name(head.zone)) or (" (" .. Name(head.zone) .. ")"))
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
	local action = Name(proc.action)
	return action:sub(1, 1):upper() .. action:sub(2) .. " (" .. Duration(proc.seconds) .. ")"
end

-- The summary would hold a whole phrase in another language: a proc the labels have no name for.
function Format.IsForeign(effect)
	for _, proc in ipairs(effect.procs) do
		if not names[proc.action] then return true end
	end
	return false
end

-- The parts of the summary: { text = "875 HP (32/s)", kind = "health", "mana" or "bonus" }.
function Format.Parts(effect, style)
	local styleLabels = current[style or "short"]
	local parts = {}
	local function Add(kind, text) parts[#parts + 1] = { kind = kind, text = text } end
	for _, restore in ipairs(effect.restores) do
		local resource = restore.resource
		Add((resource == "health" or resource == "mana") and resource or "bonus", Restore(restore, styleLabels))
	end
	if #effect.buffs > 0 then Add("bonus", Buffs(effect.buffs, styleLabels, style)) end
	if effect.xp then Add("bonus", "+" .. Round(effect.xp.percent) .. "% " .. styleLabels.xp) end
	for _, proc in ipairs(effect.procs) do Add("bonus", Proc(proc)) end
	return parts
end

-- Summary of the effect: "875 HP (32/s) · +25 Agi, +10 Sta · +5% XP". style: "short" (default) or
-- "long" ("875 health (32/s) · +25 Agility, +10 Stamina · +5% experience"). nil when the effect has
-- no restore, buff, experience bonus or proc (only text no rule understood).
function Format.Summary(effect, style)
	local parts = Format.Parts(effect, style)
	if #parts == 0 then return nil end
	for i, part in ipairs(parts) do parts[i] = part.text end
	return table.concat(parts, " · ")
end

-- The whole effect text as the client shows it (codes like "|4Sec:Sec;" expanded).
function Format.Full(effect)
	return effect.text
end
