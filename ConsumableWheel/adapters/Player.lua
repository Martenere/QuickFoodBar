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

-- Text colour that shows if `resource` ("health", "mana" or "both") is full: `full` (a colour)
-- when it is, else `normal`.
--
-- On this client current health (and sometimes mana) is a secret value: addon code cannot compare
-- or read it. So the client picks the colour: the percent goes through a step colour curve. The
-- result can be secret too; pass it straight to SetTextColor (colour:GetRGB()).
-- "both": two secret answers cannot be joined, so readable mana decides (not full: `normal`;
-- full: health decides). Secret mana gives `normal`.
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
