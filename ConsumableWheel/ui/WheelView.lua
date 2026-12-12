-- Radial wheel around the cursor: lights the slot under the cursor, fades and glides in and out.
-- Display only: no actions yet. Adapted from FlareUI's radial (MIT, see LICENSES/FlareUI.txt).
--
-- View: { Render(entries, category), Show(), Hide(), IsShown(): boolean }
local _, ns = ...

local WheelView = {}
ns.WheelView = WheelView

local NAME_ROOM = 34 -- extra gap between buttons, so the names fit
local MIN_RADIUS = 90
local NAME_MAX_WIDTH, NAME_CHORD_SHARE = 96, 0.9
local DEAD_ZONE = 22 -- cursor this close to the center selects nothing
local INTRO, OUTRO, SLIDE = 0.2, 0.13, 20 -- seconds, seconds, px the buttons glide

local View = {}

function WheelView.New()
	local frame = CreateFrame("Frame", "ConsumableWheelFrame", UIParent)
	frame:SetFrameStrata("DIALOG")
	frame:EnableMouse(false) -- the cursor is polled, not caught
	frame:Hide()

	local view = { frame = frame, buttons = {}, count = 0 }
	for k, v in pairs(View) do view[k] = v end

	view.art = ns.WheelArt.New(frame)
	view.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	view.empty:SetPoint("CENTER")

	frame:SetScript("OnUpdate", function() view:OnUpdate() end)
	return view
end

function View:Render(entries, category)
	local count = #entries
	local size = ns.WheelButton.SIZE
	local radius = ns.Wheel.Radius(count, size, NAME_ROOM, MIN_RADIUS)
	local chord = ns.Wheel.Chord(count, radius)
	local nameWidth = chord and math.min(NAME_MAX_WIDTH, chord * NAME_CHORD_SHARE) or NAME_MAX_WIDTH
	local positions = ns.Wheel.Layout(count, radius)

	local diameter = (radius + size) * 2
	self.frame:SetSize(diameter, diameter)

	for i = 1, math.max(count, #self.buttons) do
		local button = self.buttons[i]
		if i <= count then
			if not button then
				button = ns.WheelButton.New(self.frame)
				self.buttons[i] = button
			end
			button.baseX, button.baseY = positions[i].x, positions[i].y
			button.angle = ns.Wheel.Angle(i, count)
			button:SetEntry(entries[i], nameWidth, ns.Options.Get("fullEffectText"))
			button:SetSelected(false)
			button:Place(button.baseX, button.baseY)
			button:Show()
		elseif button then
			button:Hide()
		end
	end

	self.count = count
	self.selected = nil
	self.art:Layout(count, radius, size)
	self.art:SetCenterShown(count > 0)
	self.empty:SetText(count == 0 and "No " .. category.label or "")
	self:HideTooltip()
end

-- Open at the cursor. Does nothing while already open, so a repeated key press does not jump it.
function View:Show()
	if self:IsShown() then return end
	local scale = UIParent:GetEffectiveScale()
	local x, y = GetCursorPosition()
	self.frame:ClearAllPoints()
	self.frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	self.closing = false
	self:Animate(false)
	self.frame:Show()
	self:UpdateSelection()
end

-- Fade out, then hide.
function View:Hide()
	if not self.frame:IsShown() or self.closing then return end
	self.closing = true
	self:HideTooltip()
	self:Animate(true)
end

function View:IsShown()
	return self.frame:IsShown() and not self.closing
end

function View:Animate(outro)
	self.anim = { outro = outro, started = GetTime(), duration = outro and OUTRO or INTRO }
	self:Step(0)
end

-- t: animation progress, 0..1. Intro: fade in while the buttons glide out to their places.
function View:Step(t)
	local eased = ns.Wheel.Ease(t)
	local outro = self.anim.outro
	self.frame:SetAlpha(outro and 1 - t or t)
	local slide = SLIDE * (outro and eased or 1 - eased)
	for i = 1, self.count do
		local b = self.buttons[i]
		b:Place(b.baseX - math.cos(b.angle) * slide, b.baseY - math.sin(b.angle) * slide)
	end
end

function View:OnUpdate()
	if self.anim then
		local t = math.min(1, (GetTime() - self.anim.started) / self.anim.duration)
		self:Step(t)
		if t >= 1 then
			local outro = self.anim.outro
			self.anim = nil
			if outro then
				self.frame:Hide()
				return
			end
		end
	end
	-- The released slot stays lit while the wheel fades out.
	if not self.closing then self:UpdateSelection() end
end

function View:UpdateSelection()
	local scale = self.frame:GetEffectiveScale()
	local cx, cy = GetCursorPosition()
	local x, y = self.frame:GetCenter()
	if not x then return end
	local dx, dy = cx / scale - x, cy / scale - y

	local index = ns.Wheel.Pick(dx, dy, self.count, DEAD_ZONE)
	self.art:Aim(index and math.atan2(dy, dx) or nil)
	if index == self.selected then return end

	local old = self.selected and self.buttons[self.selected]
	if old then old:SetSelected(false) end
	self.selected = index
	self.art:Light(index)
	self:HideTooltip()
	local button = index and self.buttons[index]
	if button then
		button:SetSelected(true)
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(button.itemID)
		GameTooltip:Show()
	end
end

function View:HideTooltip()
	local owner = GameTooltip:GetOwner()
	if owner and owner:GetParent() == self.frame then GameTooltip:Hide() end
end
