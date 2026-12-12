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

function Player.HealthFull()
	return UnitHealth("player") >= UnitHealthMax("player")
end

-- Characters without mana count as full.
local MANA = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
function Player.ManaFull()
	local max = UnitPowerMax("player", MANA)
	return max == 0 or UnitPower("player", MANA) >= max
end
