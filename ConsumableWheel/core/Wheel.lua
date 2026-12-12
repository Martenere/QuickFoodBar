-- Wheel geometry. Pure Lua: no WoW API.
-- Positions are offsets from the wheel center, in UI units, with y up.
local _, ns = ...

local Wheel = {}
ns.Wheel = Wheel

-- Smallest radius that fits `count` buttons of `size` with `gap` between them, but not less than `minRadius`.
function Wheel.Radius(count, size, gap, minRadius)
	local circumference = count * (size + gap)
	return math.max(minRadius, circumference / (2 * math.pi))
end

-- Positions for `count` slots, first at the top, then clockwise.
function Wheel.Layout(count, radius)
	local positions = {}
	for i = 1, count do
		local angle = math.pi / 2 - (i - 1) * 2 * math.pi / count
		positions[i] = { x = radius * math.cos(angle), y = radius * math.sin(angle) }
	end
	return positions
end
