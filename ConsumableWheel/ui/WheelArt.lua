-- Wheel art under the buttons: dark backdrop, slice dividers, lit slice, hub ring, pointer, center X.
-- Adapted from FlareUI's radial "ping wheel" art (MIT, see LICENSES/FlareUI.txt). Textures are our own.
local _, ns = ...

local WheelArt = {}
ns.WheelArt = WheelArt

local MEDIA = "Interface\\AddOns\\ConsumableWheel\\media\\"
local BG_ATLAS = "Radial_Wheel_BG"
local POINTER_ATLAS = "Radial_Wheel_Select_Pointer"
local CANCEL_ICON_ATLAS = "Radial_Wheel_Icon_Close"
local CANCEL_SELECT_ATLAS = "Radial_Wheel_Select_Close"

local BG_FACTOR, BG_MIN = 3.1, 300 -- backdrop size from the button radius
local BG_FALLBACK_ALPHA = 0.65
local HUB = 24 -- dividers start here
local RING_SIZE = 56
local POINTER_SIZE = 84
local CANCEL_ICON_SIZE, CANCEL_SELECT_SIZE = 24, 48
local CANCEL_ALPHA_IDLE = 0.5
local DIVIDER_THICKNESS = 2
local OUTER_FACTOR = 0.9 -- dividers and light end this far past the button centers, in button sizes
local DIVIDER_COLOR = { 0.50, 0.38, 0.21, 0.85 } -- bronze
local RING_COLOR = { 0.50, 0.38, 0.21, 1 }
local LIT_COLOR = { 1, 0.82, 0.25 } -- gold
local GLOW_ALPHA = 0.5
local LIT_DIVIDER_ALPHA = 0.7

local Art = {}

function WheelArt.New(frame)
	local art = { frame = frame, dividers = {}, count = 0, centerShown = true }
	for k, v in pairs(Art) do art[k] = v end

	art.Background = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
	art.Background:SetPoint("CENTER")
	if ns.Atlas.Exists(BG_ATLAS) then
		art.Background:SetAtlas(BG_ATLAS)
	else
		-- No Blizzard wheel art: a dark disc.
		art.Background:SetColorTexture(0, 0, 0, BG_FALLBACK_ALPHA)
		local mask = frame:CreateMaskTexture()
		mask:SetAtlas("CircleMaskScalable")
		mask:SetAllPoints(art.Background)
		art.Background:AddMaskTexture(mask)
	end

	-- The lit slice: a ring of light cut to one slice by two half-plane masks.
	art.Glow = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
	art.Glow:SetTexture(MEDIA .. "SliceGlow")
	art.Glow:SetPoint("CENTER")
	art.Glow:SetVertexColor(LIT_COLOR[1], LIT_COLOR[2], LIT_COLOR[3], GLOW_ALPHA)
	art.MaskLow = WheelArt.HalfMask(frame, art.Glow)
	art.MaskHigh = WheelArt.HalfMask(frame, art.Glow)
	art.Glow:Hide()

	art.Ring = frame:CreateTexture(nil, "BORDER", nil, 2)
	art.Ring:SetTexture(MEDIA .. "Ring")
	art.Ring:SetSize(RING_SIZE, RING_SIZE)
	art.Ring:SetPoint("CENTER")
	art.Ring:SetVertexColor(RING_COLOR[1], RING_COLOR[2], RING_COLOR[3], RING_COLOR[4])

	art.CancelSelect = frame:CreateTexture(nil, "ARTWORK")
	art.CancelSelect:SetAtlas(CANCEL_SELECT_ATLAS)
	art.CancelSelect:SetSize(CANCEL_SELECT_SIZE, CANCEL_SELECT_SIZE)
	art.CancelSelect:SetPoint("CENTER")

	art.CancelIcon = frame:CreateTexture(nil, "OVERLAY", nil, 1)
	art.CancelIcon:SetAtlas(CANCEL_ICON_ATLAS)
	art.CancelIcon:SetSize(CANCEL_ICON_SIZE, CANCEL_ICON_SIZE)
	art.CancelIcon:SetPoint("CENTER")

	art.Pointer = frame:CreateTexture(nil, "OVERLAY", nil, 2)
	art.Pointer:SetAtlas(POINTER_ATLAS)
	art.Pointer:SetSize(POINTER_SIZE, POINTER_SIZE)
	art.Pointer:SetPoint("CENTER")

	art:Aim(nil)
	return art
end

-- Visible where the direction is within half a turn counter-clockwise of the mask rotation.
function WheelArt.HalfMask(frame, texture)
	local mask = frame:CreateMaskTexture()
	mask:SetTexture(MEDIA .. "HalfMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(texture)
	texture:AddMaskTexture(mask)
	return mask
end

-- One divider between each pair of slots; none for fewer than two slots.
function Art:Layout(count, radius, buttonSize)
	self.count = count
	local bg = math.max(BG_MIN, radius * BG_FACTOR)
	self.Background:SetSize(bg, bg)

	local outer = radius + buttonSize * OUTER_FACTOR
	self.Glow:SetSize(outer * 2, outer * 2)

	local sliced = count >= 2
	for i = 1, math.max(count, #self.dividers) do
		local line = self.dividers[i]
		if sliced and i <= count then
			if not line then
				line = self.frame:CreateLine(nil, "BORDER")
				line:SetColorTexture(1, 1, 1, 1)
				line:SetThickness(DIVIDER_THICKNESS)
				self.dividers[i] = line
			end
			local a = ns.Wheel.DividerAngle(i, count)
			local c, s = math.cos(a), math.sin(a)
			line:SetStartPoint("CENTER", self.frame, c * HUB, s * HUB)
			line:SetEndPoint("CENTER", self.frame, c * outer, s * outer)
			line:Show()
		elseif line then
			line:Hide()
		end
	end
	self:Light(nil)
end

-- Light slot `index` and its two dividers; nil lights nothing.
function Art:Light(index)
	local d = DIVIDER_COLOR
	for _, line in ipairs(self.dividers) do line:SetVertexColor(d[1], d[2], d[3], d[4]) end
	if not (index and self.count >= 2) then
		self.Glow:Hide()
		return
	end
	local low, high = ns.Wheel.SliceRange(index, self.count)
	self.MaskLow:SetRotation(low)
	self.MaskHigh:SetRotation(high - math.pi)
	self.Glow:Show()
	for _, i in ipairs({ index, (index - 2) % self.count + 1 }) do
		self.dividers[i]:SetVertexColor(LIT_COLOR[1], LIT_COLOR[2], LIT_COLOR[3], LIT_DIVIDER_ALPHA)
	end
end

-- Turn the pointer to `angle`; nil hides it and lights the center X.
function Art:Aim(angle)
	self.Pointer:SetShown(angle ~= nil)
	if angle then self.Pointer:SetRotation(angle) end
	self.CancelSelect:SetShown(angle == nil and self.centerShown)
	self.CancelIcon:SetAlpha(angle == nil and 1 or CANCEL_ALPHA_IDLE)
end

-- Show or hide the center X (hidden while the wheel shows the empty message).
function Art:SetCenterShown(shown)
	self.centerShown = shown
	self.CancelIcon:SetShown(shown)
	if not shown then self.CancelSelect:Hide() end
end
