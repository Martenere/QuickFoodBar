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
