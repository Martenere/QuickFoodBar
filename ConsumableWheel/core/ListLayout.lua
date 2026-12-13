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

-- Top-left corner for a list of `width` x `height` next to an action bar button. anchor = {
-- centerX (the button's middle), top, bottom (the bar's edges) }. Centred on the button, `gap`
-- above the bar; below it when there is no room above; on the side with more room when neither
-- fits. Kept on the screen.
function ListLayout.Beside(anchor, width, height, gap, screenWidth, screenHeight)
	local left = math.max(0, math.min(anchor.centerX - width / 2, screenWidth - width))
	local above, below = screenHeight - (anchor.top + gap), anchor.bottom - gap
	local top
	if height <= above or (height > below and above >= below) then
		top = anchor.top + gap + height
	else
		top = anchor.bottom - gap
	end
	return left, math.min(screenHeight, math.max(top, height))
end
