-- List geometry. Pure Lua: no WoW API.
-- Units are UI units. "depth" is the distance down from the list top.
local _, ns = ...

local ListLayout = {}
ns.ListLayout = ListLayout

-- Row tops (depths) for rows of `heights` with `gap` between them, and the total height.
function ListLayout.Stack(heights, gap)
	local tops, depth = {}, 0
	for i, height in ipairs(heights) do
		tops[i] = depth
		depth = depth + height + gap
	end
	return tops, #heights > 0 and depth - gap or 0
end

-- Top-left corner for a list of `width` x `height` that puts the middle of the first row under the
-- cursor, `inset` from the left edge. Moves the list to stay on the screen (y up, 0 at the bottom).
function ListLayout.Place(cursorX, cursorY, width, height, firstRowHeight, inset, screenWidth, screenHeight)
	local left = cursorX - inset
	local top = cursorY + firstRowHeight / 2
	left = math.max(0, math.min(left, screenWidth - width))
	top = math.min(screenHeight, math.max(top, height))
	return left, top
end

-- Top-left corner for a list `gap` from an action bar; anchor = { centerX, centerY (the button), top,
-- bottom, left, right (the bar; left, right optional) }. The spot above, below or beside the bar nearest
-- the button where the list fits (a tie goes across the bar's narrow side), else the roomiest.
function ListLayout.Beside(anchor, width, height, gap, screenWidth, screenHeight)
	local x, y = anchor.centerX, anchor.centerY or (anchor.top + anchor.bottom) / 2
	local function Spot(room, need, left, top)
		left = math.max(0, math.min(left, screenWidth - width))
		top = math.min(screenHeight, math.max(top, height))
		local dx = math.max(0, left - x, x - (left + width))
		local dy = math.max(0, (top - height) - y, y - top)
		return { left = left, top = top, spare = room - need, distance = math.sqrt(dx * dx + dy * dy) }
	end
	local spots = {
		Spot(screenHeight - (anchor.top + gap), height, x - width / 2, anchor.top + gap + height),
		Spot(anchor.bottom - gap, height, x - width / 2, anchor.bottom - gap),
	}
	if anchor.left then
		local near = Spot(screenWidth - (anchor.right + gap), width, anchor.right + gap, y + height / 2)
		local far = Spot(anchor.left - gap, width, anchor.left - gap - width, y + height / 2)
		if far.spare > near.spare then near, far = far, near end
		local at = anchor.top - anchor.bottom > anchor.right - anchor.left and 1 or 3
		table.insert(spots, at, far)
		table.insert(spots, at, near)
	end
	local best
	for _, spot in ipairs(spots) do
		if not best
			or (spot.spare >= 0 and (best.spare < 0 or spot.distance < best.distance - 1))
			or (best.spare < 0 and spot.spare > best.spare) then
			best = spot
		end
	end
	return best.left, best.top
end
