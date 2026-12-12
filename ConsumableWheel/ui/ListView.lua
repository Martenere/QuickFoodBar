-- List of entries that opens with its first row under the cursor: the strongest item is the quickest
-- pick, and the rest follow below. Lights the row under the cursor; fades and unfolds in and out.
-- Display only: no actions yet.
--
-- View: { Render(entries, category), Show(), Hide(), IsShown(): boolean }
local _, ns = ...

local ListView = {}
ns.ListView = ListView

local GAP = 2 -- between rows
local CURSOR_INSET = 20 -- the cursor opens this far from the left edge, over the icon
local INTRO, OUTRO = 0.2, 0.13 -- seconds
local FOLD = 0.25 -- rows start this share closer to the top and unfold down
local HEADER_GAP = 3

local View = {}

function ListView.New()
	local frame = CreateFrame("Frame", "ConsumableWheelList", UIParent)
	frame:SetFrameStrata("DIALOG")
	frame:EnableMouse(false) -- the cursor is polled, not caught
	frame:Hide()

	local view = { frame = frame, rows = {}, tops = {}, heights = {}, count = 0, width = 0 }
	for k, v in pairs(View) do view[k] = v end

	view.header = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	view.header:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 2, HEADER_GAP)

	frame:SetScript("OnUpdate", function() view:OnUpdate() end)
	return view
end

function View:Render(entries, category)
	local count = #entries
	local textWidths = {}
	for i = 1, math.max(count, #self.rows) do
		local row = self.rows[i]
		if i <= count then
			if not row then
				row = ns.ListRow.New(self.frame)
				self.rows[i] = row
			end
			textWidths[i] = row:SetEntry(entries[i])
			row:SetSelected(false)
			row:Show()
		elseif row then
			row:Hide()
		end
	end

	-- One effect column width for all rows: the widest text, within limits.
	local detailWidth = ns.ListLayout.ColumnWidth(textWidths, ns.ListRow.DETAIL_MIN, ns.ListRow.DETAIL_MAX)
	local heights = {}
	for i = 1, count do heights[i] = self.rows[i]:Fit(detailWidth) end

	local tops, height = ns.ListLayout.Stack(heights, GAP)
	self.tops, self.heights, self.count = tops, heights, count
	self.width = ns.ListRow.Width(detailWidth)
	self.frame:SetSize(self.width, math.max(height, 1))
	self.selected = nil
	self.header:SetText(count > 0 and category.label or "No " .. category.label)
	self:PlaceRows(1)
end

-- k: 0..1, how far the rows have unfolded from the top.
function View:PlaceRows(k)
	local scale = 1 - FOLD * (1 - k)
	for i = 1, self.count do
		local row = self.rows[i]
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, -self.tops[i] * scale)
	end
end

-- Open with the first row under the cursor. Does nothing while already open.
function View:Show()
	if self:IsShown() then return end
	local scale = UIParent:GetEffectiveScale()
	local x, y = GetCursorPosition()
	local left, top = ns.ListLayout.Place(x / scale, y / scale, self.width, self.frame:GetHeight(),
		self.heights[1] or 0, CURSOR_INSET, UIParent:GetWidth(), UIParent:GetHeight())
	self.frame:ClearAllPoints()
	self.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	self.closing = false
	self:Animate(false)
	self.frame:Show()
	self:UpdateSelection()
end

-- Fade out, then hide.
function View:Hide()
	if not self.frame:IsShown() or self.closing then return end
	self.closing = true
	self:Animate(true)
end

function View:IsShown()
	return self.frame:IsShown() and not self.closing
end

function View:Animate(outro)
	self.anim = { outro = outro, started = GetTime(), duration = outro and OUTRO or INTRO }
	self:Step(0)
end

-- t: animation progress, 0..1.
function View:Step(t)
	local eased = ns.Tween.Ease(t)
	if self.anim.outro then
		self.frame:SetAlpha(1 - t)
		self:PlaceRows(1 - eased)
	else
		self.frame:SetAlpha(t)
		self:PlaceRows(eased)
	end
end

function View:OnUpdate()
	if self.anim then
		local t = ns.Tween.Progress(self.anim.started, GetTime(), self.anim.duration)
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
	-- The released row stays lit while the list fades out.
	if not self.closing then self:UpdateSelection() end
end

function View:UpdateSelection()
	local left, top = self.frame:GetLeft(), self.frame:GetTop()
	if not left then return end
	local scale = self.frame:GetEffectiveScale()
	local cx, cy = GetCursorPosition()
	local index = ns.ListLayout.Pick(cx / scale - left, top - cy / scale, self.width, self.tops, self.heights)
	if index == self.selected then return end

	local old = self.selected and self.rows[self.selected]
	if old then old:SetSelected(false) end
	self.selected = index
	local row = index and self.rows[index]
	if row then row:SetSelected(true) end
end
