-- Animation helpers. Pure Lua: no WoW API.
local _, ns = ...

local Tween = {}
ns.Tween = Tween

-- Progress 0..1 of an animation that started at `started` and lasts `duration`.
function Tween.Progress(started, now, duration)
	return math.max(0, math.min(1, (now - started) / duration))
end

-- Ease in and out (cubic), t in 0..1.
function Tween.Ease(t)
	if t < 0.5 then return 4 * t * t * t end
	return 1 - ((-2 * t + 2) ^ 3) / 2
end
