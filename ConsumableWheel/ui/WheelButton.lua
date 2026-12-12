-- One wheel slot: round icon with a rim, stack count, and the item name and effect under it.
-- Adapted from FlareUI's radial buttons (MIT, see LICENSES/FlareUI.txt).
local _, ns = ...

local WheelButton = {}
ns.WheelButton = WheelButton

WheelButton.SIZE = 52 -- outer diameter, rim included
local ICON_SIZE = 46
local BORDER = 3
local IDLE_SCALE = 0.88 -- the selected button is full size
local NAME_GAP = 3
local NAME_COLOR = { 0.85, 0.85, 0.85 }
local NAME_ALPHA_IDLE, NAME_ALPHA_SELECTED = 0.6, 1
local DETAIL_COLOR = { 0.45, 0.85, 0.45 } -- muted tooltip green
local DETAIL_MAX_LINES_FULL = 6
local BORDER_COLOR = { 0.50, 0.38, 0.21 } -- bronze
local CIRCLE_MASK = "CircleMaskScalable"
local UNKNOWN_ICON = 134400

-- First rim style whose atlases the client has; nil draws a plain bronze rim.
local ROUND_STYLES = {
	{ mask = "talents-node-circle-mask", idle = "talents-node-circle-gray", tint = { 0.92, 0.76, 0.52 }, iconFactor = 1.00 },
	{ mask = "CircleMaskScalable", idle = "Azerite-Trait-Ring", tint = { 1, 1, 1 }, iconFactor = 0.74 },
}

local style
local function RoundStyle()
	if style == nil then
		style = false
		for _, s in ipairs(ROUND_STYLES) do
			if ns.Atlas.Exists(s.mask) and ns.Atlas.Exists(s.idle) then
				style = s
				break
			end
		end
	end
	return style or nil
end

local Button = {}

function WheelButton.New(parent)
	local button = CreateFrame("Frame", nil, parent)
	button:SetSize(ICON_SIZE, ICON_SIZE)
	local s = RoundStyle()

	-- Plain rim: a bronze disc behind the icon, clipped to a circle.
	button.Rim = button:CreateTexture(nil, "BACKGROUND")
	button.Rim:SetColorTexture(BORDER_COLOR[1], BORDER_COLOR[2], BORDER_COLOR[3])
	button.Rim:SetPoint("CENTER")
	button.Rim:SetSize(WheelButton.SIZE, WheelButton.SIZE)
	local rimMask = button:CreateMaskTexture()
	rimMask:SetAtlas(CIRCLE_MASK)
	rimMask:SetAllPoints(button.Rim)
	button.Rim:AddMaskTexture(rimMask)
	button.Rim:SetShown(s == nil)

	button.Icon = button:CreateTexture(nil, "ARTWORK")
	button.Icon:SetPoint("CENTER")
	local iconSize = s and WheelButton.SIZE * s.iconFactor or WheelButton.SIZE - BORDER * 2
	button.Icon:SetSize(iconSize, iconSize)
	button.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local iconMask = button:CreateMaskTexture()
	iconMask:SetAtlas(s and s.mask or CIRCLE_MASK)
	iconMask:SetAllPoints(button.Icon)
	button.Icon:AddMaskTexture(iconMask)

	if s then
		button.RimArt = button:CreateTexture(nil, "OVERLAY", nil, 1)
		button.RimArt:SetPoint("CENTER")
		button.RimArt:SetSize(WheelButton.SIZE, WheelButton.SIZE)
		button.RimArt:SetAtlas(s.idle)
		button.RimArt:SetVertexColor(s.tint[1], s.tint[2], s.tint[3])
	end

	button.Count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	button.Count:SetPoint("BOTTOMRIGHT", -2, 2)

	button.Name = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	button.Name:SetPoint("TOP", button, "BOTTOM", 0, -NAME_GAP)
	button.Name:SetTextColor(NAME_COLOR[1], NAME_COLOR[2], NAME_COLOR[3])
	button.Name:SetWordWrap(false)
	button.Name:SetMaxLines(1)

	button.Detail = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	button.Detail:SetPoint("TOP", button.Name, "BOTTOM", 0, -1)
	button.Detail:SetTextColor(DETAIL_COLOR[1], DETAIL_COLOR[2], DETAIL_COLOR[3])

	for k, v in pairs(Button) do button[k] = v end
	button:SetSelected(false)
	return button
end

-- nameWidth: room for the name and detail; longer names end in "...".
-- full: the detail is the whole effect text, wrapped; else one line.
function Button:SetEntry(entry, nameWidth, full)
	self.itemID = entry.itemID
	self.Icon:SetTexture(entry.icon or UNKNOWN_ICON)
	self.Count:SetText(entry.count > 1 and entry.count or "")
	self.Name:SetWidth(nameWidth)
	self.Name:SetText(entry.name or "")
	self.Detail:SetWidth(nameWidth)
	self.Detail:SetWordWrap(full)
	self.Detail:SetMaxLines(full and DETAIL_MAX_LINES_FULL or 1)
	self.Detail:SetText(entry.detail or "")
end

-- Place the button center at (x, y) from the parent center. Offsets are in the button's own
-- scale, so they are divided by it: the idle scale does not pull the button in.
function Button:Place(x, y)
	self.x, self.y = x, y
	local scale = self:GetScale()
	self:ClearAllPoints()
	self:SetPoint("CENTER", self:GetParent(), "CENTER", x / scale, y / scale)
end

function Button:SetSelected(selected)
	self:SetScale(selected and 1 or IDLE_SCALE)
	self.Name:SetAlpha(selected and NAME_ALPHA_SELECTED or NAME_ALPHA_IDLE)
	self.Detail:SetAlpha(selected and NAME_ALPHA_SELECTED or NAME_ALPHA_IDLE)
	if self.x then self:Place(self.x, self.y) end
end
