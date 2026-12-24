-- The action bar button: a macro running "/qfb toggle", which the player drops into an action bar
-- slot. Addons cannot put their own buttons on Blizzard's bars; macros they can.
local addonName, ns = ...

local ActionBar = {}
ns.ActionBar = ActionBar

ActionBar.MACRO_NAME = addonName
ActionBar.MACRO_BODY = "/qfb toggle"
ActionBar.MACRO_ICON = "INV_Misc_Food_15" -- a chicken leg
ActionBar.SLICE = 2000 -- frames per step of the warm-up walk (about 3 ms in the client)
ActionBar.SLOTS = 180 -- action slots a player can place a macro in
ActionBar.MISS_WAIT = 10 -- seconds before a full walk that found nothing may run again

-- Find or make the macro (account-wide) and put it on the cursor, so the player can drop it on a
-- bar. Returns true, or false and the reason.
function ActionBar.PickUpMacro()
	if InCombatLockdown() then return false, "not in combat" end
	local index = GetMacroIndexByName(ActionBar.MACRO_NAME)
	if index == 0 then
		local ok, made = pcall(CreateMacro, ActionBar.MACRO_NAME, ActionBar.MACRO_ICON, ActionBar.MACRO_BODY, nil)
		if not ok or not made or made == 0 then return false, "no free account macro slot" end
		index = made
	end
	PickupMacro(index)
	return true
end

-- Every action button in the UI, any bar addon's, by walking all frames and keeping those with the
-- secure contract a click needs (a "type" attribute, or Blizzard's numeric `action`). New frames come
-- last in the client's walk, so a walk goes on from where the last one ended.
local known, seen, last, missedAt = {}, {}, nil, nil

local function Forbidden(f)
	return f.IsForbidden and f:IsForbidden()
end

local function Kept(f)
	return not Forbidden(f) and (f:GetAttribute("type") ~= nil or type(f.action) == "number")
end

-- Walk on, at most `budget` frames (all when nil). True when the walk reached the last frame.
local function Walk(budget)
	if not EnumerateFrames then return true end
	local f, n = EnumerateFrames(last), 0
	while f do
		last, n = f, n + 1
		local ok, kept = pcall(Kept, f)
		if ok and kept and not seen[f] then
			seen[f] = true
			known[#known + 1] = f
		end
		if budget and n >= budget then return false end
		f = EnumerateFrames(f)
	end
	return true
end

-- Walk the frames in small steps, one per rendered frame, so no step is felt.
function ActionBar.Warm()
	local function Step()
		if not Walk(ActionBar.SLICE) then C_Timer.After(0, Step) end
	end
	C_Timer.After(0, Step)
end

-- The action slot a button shows now. Blizzard's buttons page by ID and have no "action" attribute.
local function Slot(f)
	local kind = f:GetAttribute("type")
	if kind ~= nil and kind ~= "action" then return nil end
	local slot = tonumber(f:GetAttribute("action")) or f.action
	return type(slot) == "number" and slot or nil
end

local function Holds(f, index)
	if not f:IsVisible() then return false end
	local slot = Slot(f)
	if not slot then return false end
	local kind, id = GetActionInfo(slot)
	return kind == "macro" and id == index
end

local function Pick(index)
	for _, f in ipairs(GetMouseFoci and GetMouseFoci() or {}) do
		if type(f) == "table" and f.GetAttribute and not Forbidden(f) and Holds(f, index) then return f end
	end
	local first
	for _, f in ipairs(known) do
		if Holds(f, index) then
			if f:IsMouseOver() then return f end
			first = first or f
		end
	end
	return first
end

local function OnSomeSlot(index)
	for slot = 1, ActionBar.SLOTS do
		local kind, id = GetActionInfo(slot)
		if kind == "macro" and id == index then return true end
	end
	return false
end

-- The button holding macro `index`, or nil.
local function Find(index)
	local hit = Pick(index)
	if hit then return hit end
	Walk()
	hit = Pick(index)
	if hit or (missedAt and GetTime() - missedAt < ActionBar.MISS_WAIT) or not OnSomeSlot(index) then return hit end
	last = nil
	Walk()
	hit = Pick(index)
	missedAt = not hit and GetTime() or nil
	return hit
end

-- Edges of `frame` in UIParent units.
local function Edges(frame)
	local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return frame:GetLeft() * k, frame:GetRight() * k, frame:GetTop() * k, frame:GetBottom() * k
end

local function AnchorFor(button)
	local left, right, top, bottom = Edges(button)
	local anchor = { frame = button, centerX = (left + right) / 2, centerY = (top + bottom) / 2,
		left = left, right = right, top = top, bottom = bottom }
	-- The whole bar, so the list does not cover its other buttons: the first parent that (all but a
	-- quarter of the button, which bar addons draw past the edge) encloses the button and is clearly
	-- bigger. Blizzard wraps each button in a frame of its own size; a parent need not enclose its children.
	local slackX, slackY = (right - left) / 4, (top - bottom) / 4
	local bar = button:GetParent()
	while bar and bar ~= UIParent do
		if bar:GetTop() then
			local barLeft, barRight, barTop, barBottom = Edges(bar)
			local width, height = barRight - barLeft, barTop - barBottom
			local encloses = barLeft <= left + slackX and barRight >= right - slackX
				and barTop >= top - slackY and barBottom <= bottom + slackY
			if encloses and (width > (right - left) * 1.5 or height > (top - bottom) * 1.5) then
				if width < UIParent:GetWidth() / 2 or height < UIParent:GetHeight() / 2 then
					anchor.left, anchor.right, anchor.top, anchor.bottom = barLeft, barRight, barTop, barBottom
				end
				break
			end
		end
		bar = bar:GetParent()
	end
	return anchor
end

-- Where the list should open after the macro ran: the action button holding it and its bar. nil
-- when none is found (the macro was typed, or is on no shown button). Returns { frame, centerX,
-- centerY, top, bottom, left, right } in UIParent units (see ListLayout.Beside).
function ActionBar.Anchor()
	local index = GetMacroIndexByName(ActionBar.MACRO_NAME)
	if index == 0 then return nil end
	local button = Find(index)
	return button and AnchorFor(button)
end
