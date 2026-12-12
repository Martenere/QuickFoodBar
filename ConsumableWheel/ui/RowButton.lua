-- Secure behaviour of a list row, shared by every skin. A left-click, on release, uses the item; in
-- press mode a right-click is taken too (the view closes the list on it). Change rows only out of
-- combat.
--
-- A skin builds the look on top (see skins/Skins.lua): it gives the row Paint(entry, key),
-- Fit(width) -> height, SetSelected(selected) and a Name font string. The behaviour here never
-- depends on the look.
local _, ns = ...

local RowButton = {}
ns.RowButton = RowButton

RowButton.GREEN = GREEN_FONT_COLOR or CreateColor(0.1, 1, 0.1)
RowButton.WHITE = HIGHLIGHT_FONT_COLOR or CreateColor(1, 1, 1)
RowButton.GREY = GRAY_FONT_COLOR or CreateColor(0.5, 0.5, 0.5)
RowButton.UNKNOWN_ICON = 134400
local COMMON = 1

-- handlers: { OnClick(row), OnEnter(row), OnLeave(row) }
function RowButton.New(parent, name, handlers)
	local row = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
	row:RegisterForClicks("LeftButtonUp")
	row:SetAttribute("useOnKeyDown", false) -- act on release: slide off the row to cancel
	row:SetAttribute("type1", "item")
	row:SetScript("PostClick", function(self) handlers.OnClick(self) end)
	row:SetScript("OnEnter", function(self) handlers.OnEnter(self) end)
	row:SetScript("OnLeave", function(self) handlers.OnLeave(self) end)
	row.SetEntry = RowButton.SetEntry
	row.SetRightClickCloses = RowButton.SetRightClickCloses
	return row
end

-- entry: a list entry (App.Entries). key: hotkey text ("1".."9") or nil.
function RowButton.SetEntry(row, entry, key)
	row.entry = entry
	row:SetAttribute("item", "item:" .. entry.itemID)
	row:Paint(entry, key)
end

-- rightCloses: also take right-clicks, which use nothing.
function RowButton.SetRightClickCloses(row, rightCloses)
	if rightCloses then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") else row:RegisterForClicks("LeftButtonUp") end
end

-- Helpers for skins.

-- Name colour: `common` ({ r, g, b }) for common items, else the item quality colour.
function RowButton.NameColor(common, quality)
	if quality == nil or quality == COMMON then return common[1], common[2], common[3] end
	if C_Item and C_Item.GetItemQualityColor then
		local r, g, b = C_Item.GetItemQualityColor(quality)
		if r then return r, g, b end
	end
	return 1, 1, 1
end

-- Effect text colour: `bonus` when the effect gives a bonus; `full` when its resource is full; else
-- `normal`. The result can be a secret colour (see Player.FullColor): pass it to SetTextColor with
-- color:GetRGB(), never read it.
function RowButton.DetailColor(entry, normal, full, bonus)
	if entry.bonus then return bonus or RowButton.GREEN end
	if entry.resource then return ns.Player.FullColor(entry.resource, normal or RowButton.WHITE, full or RowButton.GREY) end
	return normal or RowButton.WHITE
end
