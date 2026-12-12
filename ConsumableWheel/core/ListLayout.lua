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

-- Row at (x, depth) from the list's top-left corner. A gap belongs to the row above it.
-- nil outside the list.
function ListLayout.Pick(x, depth, width, tops, heights)
	local count = #tops
	if count == 0 or x < 0 or x > width or depth < 0 then return nil end
	if depth > tops[count] + heights[count] then return nil end
	for i = count, 1, -1 do
		if depth >= tops[i] then return i end
	end
end

-- Width of a column that fits its widest text (`widths`), but not less than `min` or more than `max`.
-- Text wider than `max` wraps.
function ListLayout.ColumnWidth(widths, min, max)
	local widest = min
	for _, width in ipairs(widths) do widest = math.max(widest, width) end
	return math.min(widest, max)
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
