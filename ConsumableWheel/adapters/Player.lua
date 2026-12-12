-- Read the player through the WoW API.
local _, ns = ...

local Player = {}
ns.Player = Player

function Player.Level()
	return UnitLevel("player")
end
