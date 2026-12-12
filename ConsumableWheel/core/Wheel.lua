-- Wheel geometry. Pure Lua: no WoW API.
-- Positions are offsets from the wheel center, in UI units, with y up.
-- Angles are in radians, counter-clockwise from the right. Slot 1 is at the top; slots go clockwise.
local _, ns = ...

local Wheel = {}
ns.Wheel = Wheel

local TAU = 2 * math.pi
local QUARTER = math.pi / 2

-- Smallest radius that fits `count` buttons of `size` with `gap` between them, but not less than `minRadius`.
function Wheel.Radius(count, size, gap, minRadius)
	local circumference = count * (size + gap)
	return math.max(minRadius, circumference / TAU)
end

-- Center angle of slot `i`.
function Wheel.Angle(i, count)
	return QUARTER - (i - 1) * TAU / count
end

-- Angle of the divider between slot `i` and slot `i + 1`.
function Wheel.DividerAngle(i, count)
	return Wheel.Angle(i, count) - TAU / count / 2
end

-- Angles of the two edges of slot `i`: low < high.
function Wheel.SliceRange(i, count)
	local mid, half = Wheel.Angle(i, count), TAU / count / 2
	return mid - half, mid + half
end

-- Positions for `count` slots.
function Wheel.Layout(count, radius)
	local positions = {}
	for i = 1, count do
		local angle = Wheel.Angle(i, count)
		positions[i] = { x = radius * math.cos(angle), y = radius * math.sin(angle) }
	end
	return positions
end

-- Distance between the centers of two neighbour slots. nil for fewer than two slots.
function Wheel.Chord(count, radius)
	if count < 2 then return nil end
	return 2 * radius * math.sin(math.pi / count)
end

-- Slot that owns the direction (dx, dy) from the center. nil inside the dead zone or for no slots.
function Wheel.Pick(dx, dy, count, deadZone)
	if count == 0 or dx * dx + dy * dy <= deadZone * deadZone then return nil end
	local interval = TAU / count
	local fromTop = (QUARTER - math.atan2(dy, dx)) % TAU
	return math.floor((fromTop + interval / 2) / interval) % count + 1
end

-- Ease in and out (cubic), t in 0..1.
function Wheel.Ease(t)
	if t < 0.5 then return 4 * t * t * t end
	return 1 - ((-2 * t + 2) ^ 3) / 2
end
