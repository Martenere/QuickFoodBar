-- Secure behaviour of a list row, shared by every skin. A left-click, on release, uses the item; in
-- press mode a right-click is taken too (the view closes the list on it). Change rows only out of
-- combat.
--
-- An item that goes on a weapon (entry.weapons, see Player.Weapons): with one weapon the click applies
-- it there (the secure attribute "target-slot"); with two the click uses nothing and the view asks
-- which (row.choose). A step entry names its weapon itself (entry.targetSlot). With no weapon the
-- item goes to the cursor, as from the bags.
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

-- handlers: { OnClick(row, mouseButton), OnEnter(row), OnLeave(row) }
function RowButton.New(parent, name, handlers)
	local row = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
	row:RegisterForClicks("LeftButtonUp")
	row:SetAttribute("useOnKeyDown", false) -- act on release: slide off the row to cancel
	row:SetAttribute("type1", "item")
	row:SetScript("PostClick", function(self, button) handlers.OnClick(self, button) end)
	row:SetScript("OnEnter", function(self) handlers.OnEnter(self) end)
	row:SetScript("OnLeave", function(self) handlers.OnLeave(self) end)
	row.SetEntry = RowButton.SetEntry
	row.SetRightClickCloses = RowButton.SetRightClickCloses
	return row
end

-- The weapon slot a click on `entry` applies it to (or nil), and whether the player must choose one.
function RowButton.Target(entry)
	local weapons = entry.weapons or {}
	return entry.targetSlot or (#weapons == 1 and weapons[1].slot) or nil, entry.targetSlot == nil and #weapons > 1
end

-- entry: a list entry (App.Entries). key: hotkey text ("1".."9") or nil.
function RowButton.SetEntry(row, entry, key)
	row.entry = entry
	row.target, row.choose = RowButton.Target(entry)
	row:SetAttribute("item", "item:" .. entry.itemID)
	row:SetAttribute("target-slot", row.target)
	row:SetAttribute("type1", not row.choose and "item" or nil)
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

local DIM = CreateColor(0.5, 0.5, 0.5) -- a wasted item's name
local ICON_NORMAL, ICON_DIM = CreateColor(1, 1, 1), CreateColor(0.45, 0.45, 0.45)
local colors = {} -- one colour object per rgb: Player.FullColor keeps a curve per colour object

local function Color(r, g, b)
	local key = r .. "," .. g .. "," .. b
	colors[key] = colors[key] or CreateColor(r, g, b)
	return colors[key]
end

-- True when the player wants wasted items greyed and the item can be one: its effect is active
-- already (entry.active), or it gives only health/mana.
local function Dims(entry)
	return entry.dimWhenFull and (entry.active or (entry.resource ~= nil and not entry.bonus))
end

-- Name colour object: NameColor, but grey while the item would be wasted (entry.dimWhenFull, and its
-- effect is active or its resource is full). Can be secret: use color:GetRGB() straight in
-- SetTextColor.
function RowButton.NameColorObject(entry, common)
	local normal = Color(RowButton.NameColor(common, entry.quality))
	if not Dims(entry) then return normal end
	if entry.active then return DIM end
	return ns.Player.FullColor(entry.resource, normal, DIM)
end

-- Icon tint colour object: white, or dark grey while the item would be wasted. Can be secret: use
-- color:GetRGB() straight in SetVertexColor.
function RowButton.IconTint(entry)
	if not Dims(entry) then return ICON_NORMAL end
	if entry.active then return ICON_DIM end
	return ns.Player.FullColor(entry.resource, ICON_NORMAL, ICON_DIM)
end

-- Effect text colour: `bonus` when the effect gives a bonus; `full` when its resource is full; else
-- `normal`. The result can be a secret colour (see Player.FullColor): pass it to SetTextColor with
-- color:GetRGB(), never read it.
function RowButton.DetailColor(entry, normal, full, bonus)
	if entry.bonus then return bonus or RowButton.GREEN end
	if entry.resource then return ns.Player.FullColor(entry.resource, normal or RowButton.WHITE, full or RowButton.GREY) end
	return normal or RowButton.WHITE
end
