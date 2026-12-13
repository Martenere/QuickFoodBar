-- The action bar button: a macro running "/qfb toggle", which the player drops into an action bar
-- slot. Addons cannot put their own buttons on Blizzard's bars; macros they can.
local addonName, ns = ...

local ActionBar = {}
ns.ActionBar = ActionBar

ActionBar.MACRO_NAME = addonName
ActionBar.MACRO_BODY = "/qfb toggle"
ActionBar.MACRO_ICON = "INV_Misc_Food_15" -- a chicken leg
-- Blizzard's action buttons: global name prefix, 12 buttons each.
ActionBar.BUTTONS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
	"MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }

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

-- Edges of `frame` in UIParent units.
local function Edges(frame)
	local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return frame:GetLeft() * k, frame:GetRight() * k, frame:GetTop() * k, frame:GetBottom() * k
end

-- Where the list should open after the macro ran: the Blizzard action button holding it (the one
-- under the mouse, else the first shown) and its bar. nil when none is found (another bar addon, or
-- the macro was typed). Returns { frame, centerX, top, bottom } in UIParent units.
function ActionBar.Anchor()
	local index = GetMacroIndexByName(ActionBar.MACRO_NAME)
	if index == 0 then return nil end
	local first, under
	for _, prefix in ipairs(ActionBar.BUTTONS) do
		for i = 1, 12 do
			local button = _G[prefix .. i]
			if button and button.action and button:IsVisible() then
				local kind, id = GetActionInfo(button.action)
				if kind == "macro" and id == index then
					first = first or button
					if button:IsMouseOver() then under = button end
				end
			end
		end
	end
	local button = under or first
	if not button then return nil end
	local left, right, top, bottom = Edges(button)
	-- The whole bar, so the list does not cover its other rows.
	local bar = button:GetParent()
	if bar and bar ~= UIParent and bar:GetTop() then
		local _, _, barTop, barBottom = Edges(bar)
		top, bottom = math.max(top, barTop), math.min(bottom, barBottom)
	end
	return { frame = button, centerX = (left + right) / 2, top = top, bottom = bottom }
end
