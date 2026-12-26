-- Read the player through the WoW API.
local _, ns = ...

local Player = {}
ns.Player = Player

function Player.Level()
	return UnitLevel("player")
end

-- Secure frames (the clickable rows) cannot change now.
function Player.InCombat()
	return InCombatLockdown()
end

-- Player.FullColor: the text colour `full` when `resource` ("health", "mana" or "both") is full, else
-- `normal`. Health (and sometimes mana) is secret to addons, so the client picks the colour through a
-- step curve. The result can be secret too: pass it straight to SetTextColor (colour:GetRGB()).
local MANA = Enum and Enum.PowerType and Enum.PowerType.Mana or 0

local function Readable(v)
	return v ~= nil and not (issecretvalue and issecretvalue(v))
end

local curves = {}
local function StepCurve(normal, full)
	curves[normal] = curves[normal] or {}
	local curve = curves[normal][full]
	if not curve then
		curve = C_CurveUtil.CreateColorCurve()
		curve:SetType(Enum.LuaCurveType.Step)
		curve:AddPoint(0, normal)
		curve:AddPoint(1, full) -- only exactly 100 % reaches this point
		curves[normal][full] = curve
	end
	return curve
end

-- Mana is full: true, false, or nil when it is secret. No mana bar counts as full.
local function ManaFull()
	local current, max = UnitPower("player", MANA), UnitPowerMax("player", MANA)
	if not (Readable(current) and Readable(max)) then return nil end
	return max == 0 or current >= max
end

function Player.FullColor(resource, normal, full)
	if not (C_CurveUtil and C_CurveUtil.CreateColorCurve and UnitHealthPercent) then return normal end
	local curve = StepCurve(normal, full)
	if resource == "health" then
		return UnitHealthPercent("player", false, curve)
	elseif resource == "mana" then
		local manaFull = ManaFull()
		if manaFull ~= nil then return manaFull and full or normal end
		return UnitPowerPercent("player", MANA, false, curve)
	elseif resource == "both" then
		if ManaFull() then return UnitHealthPercent("player", false, curve) end
	end
	return normal
end

local MAIN_HAND, OFF_HAND = 16, 17
local WEAPON = Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2

local WEAPON_SLOT = { [MAIN_HAND] = 0, [OFF_HAND] = 1 } -- Enum.WeaponSlot
local TEMPORARY = Enum and Enum.ItemEnchantType and Enum.ItemEnchantType.Temporary or 2

-- The weapon in `slot` carries a stone or an oil with time left. A class effect (a shaman's weapon
-- spell) is another type and shares the weapon with one. False when the client does not say.
local function Enchanted(slot)
	if not C_Item.GetWeaponEnchantInfo then return false end
	local ok, effects = pcall(C_Item.GetWeaponEnchantInfo, WEAPON_SLOT[slot])
	if not ok or not Readable(effects) or type(effects) ~= "table" then return false end
	for _, e in ipairs(effects) do
		if Readable(e) and type(e) == "table" and Readable(e.hasEnchant) and Readable(e.enchantType)
			and Readable(e.timeLeft) and e.hasEnchant and e.enchantType == TEMPORARY and e.timeLeft > 0 then
			return true
		end
	end
	return false
end

-- The equipped weapons a stone or oil can go on: { { slot, name, icon, quality, enchanted } }, main
-- hand first. enchanted: see Enchanted. An off hand that holds a shield or a held item is left out.
function Player.Weapons()
	local weapons = {}
	for _, slot in ipairs({ MAIN_HAND, OFF_HAND }) do
		local itemID = GetInventoryItemID("player", slot)
		if itemID then
			local _, _, _, _, icon, classID = C_Item.GetItemInfoInstant(itemID)
			if classID == WEAPON then
				local name, _, quality = C_Item.GetItemInfo(itemID)
				weapons[#weapons + 1] = { slot = slot, name = name, icon = icon, quality = quality,
					enchanted = Enchanted(slot) }
			end
		end
	end
	return weapons
end

-- The player has the buff of `spellID` now. False for a nil spell, and when the client does not say
-- (no API, an error, a secret answer): a read that fails must never stop the list.
function Player.HasBuff(spellID)
	if spellID == nil or not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return false end
	local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
	if not ok or (issecretvalue and issecretvalue(aura)) then return false end
	return aura ~= nil
end
