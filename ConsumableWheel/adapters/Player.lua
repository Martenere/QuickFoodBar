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
