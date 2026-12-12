-- List of entries that opens with its first row under the cursor: the strongest item is the quickest
-- pick, and the rest follow below. Lights the row under the cursor; fades and unfolds in and out.
-- Display only: no actions yet.
--
-- View: { Render(entries, category), Show(), Hide(), IsShown(): boolean }
local _, ns = ...

local ListView = {}
ns.ListView = ListView

local GAP = 1 -- between rows
local CURSOR_INSET = 15 -- the cursor opens this far from the rows' left edge, over the icon
local INSET = 10 -- between the border and the rows
local HEADER_HEIGHT = 8 -- room under the header strip, which sits on the top border
local INTRO, OUTRO = 0.2, 0.13 -- seconds
local FOLD = 0.25 -- rows start this share closer to the top and unfold down

-- Blizzard's dialog panel: dark background, gold border, gold header strip.
local BACKDROP = {
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
	tile = true, tileSize = 32, edgeSize = 24,
	insets = { left = 7, right = 7, top = 7, bottom = 7 },
}
local HEADER_TEXTURE = "Interface\\DialogFrame\\UI-DialogBox-Header"
local HEADER_ROOM = 130 -- header strip width past the title text
local HEADER_HEIGHT_TEXTURE, HEADER_RAISE, TITLE_DROP = 64, 12, 14

local View = {}

function ListView.New()
	local frame = CreateFrame("Frame", "ConsumableWheelList", UIParent, "BackdropTemplate")
	frame:SetFrameStrata("DIALOG")
	frame:SetBackdrop(BACKDROP)
	frame:EnableMouse(false) -- the cursor is polled, not caught
	frame:Hide()

	local view = { frame = frame, rows = {}, tops = {}, heights = {}, count = 0, width = 0 }
	for k, v in pairs(View) do view[k] = v end

	view.headerStrip = frame:CreateTexture(nil, "ARTWORK")
	view.headerStrip:SetTexture(HEADER_TEXTURE)
	view.headerStrip:SetHeight(HEADER_HEIGHT_TEXTURE)
	view.headerStrip:SetPoint("TOP", 0, HEADER_RAISE)

	view.header = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	view.header:SetPoint("TOP", view.headerStrip, "TOP", 0, -TITLE_DROP)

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
	self.frame:SetSize(self.width + INSET * 2, height + HEADER_HEIGHT + INSET * 2)
	self.selected = nil
	self.header:SetText(count > 0 and category.label or "No " .. category.label)
	self.headerStrip:SetWidth(self.header:GetStringWidth() + HEADER_ROOM)
	self:PlaceRows(1)
end

-- k: 0..1, how far the rows have unfolded from the top.
function View:PlaceRows(k)
	local scale = 1 - FOLD * (1 - k)
	for i = 1, self.count do
		local row = self.rows[i]
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", self.frame, "TOPLEFT", INSET, -(INSET + HEADER_HEIGHT + self.tops[i] * scale))
	end
end

-- Open with the first row under the cursor. Does nothing while already open.
function View:Show()
	if self:IsShown() then return end
	local scale = UIParent:GetEffectiveScale()
	local x, y = GetCursorPosition()
	-- Place the whole frame: the first row's middle sits INSET + HEADER_HEIGHT below the frame top.
	local firstRow = (self.heights[1] or 0) + 2 * (INSET + HEADER_HEIGHT)
	local left, top = ns.ListLayout.Place(x / scale, y / scale, self.frame:GetWidth(), self.frame:GetHeight(),
		firstRow, INSET + CURSOR_INSET, UIParent:GetWidth(), UIParent:GetHeight())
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
	local x, depth = cx / scale - left - INSET, top - cy / scale - INSET - HEADER_HEIGHT
	local index = ns.ListLayout.Pick(x, depth, self.width, self.tops, self.heights)
	if index == self.selected then return end

	local old = self.selected and self.rows[self.selected]
	if old then old:SetSelected(false) end
	self.selected = index
	local row = index and self.rows[index]
	if row then row:SetSelected(true) end
end
