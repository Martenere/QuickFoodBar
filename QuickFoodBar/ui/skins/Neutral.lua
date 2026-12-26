-- Neutral skin (the original look): separate dark warm brown rows, Blizzard gold, a gold glow and
-- bar on the lit row, rounded hotkey caps outside the rows on the left, boxed tabs. Fades and unfolds.
local _, ns = ...

local G = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
local GOLD = { G.r, G.g, G.b }

local ICON, PAD, TEXT_GAP = 30, 4, 7
local KEY_SIZE, KEY_GAP, KEY_RADIUS = 17, 4, 3 -- odd size, so the number has a middle pixel
local BG = { 0.08, 0.06, 0.04, 0.55 }
local GLOW_ALPHA = 0.3
local ACCENT_WIDTH = 2
local KEY_FILL = { 0.07, 0.06, 0.05 } -- opaque: see Chrome.RoundRect
local KEY_RIM, KEY_RIM_LIT = { 0.27, 0.25, 0.22 }, { GOLD[1] * 0.9, GOLD[2] * 0.9, GOLD[3] * 0.9 }
local KEY_TEXT = { 0.8, 0.8, 0.78 }
local KEY_FONT = NumberFontNormal and NumberFontNormal:GetFont() or "Fonts\\ARIALN.TTF" -- action bar digits

local TAB = {
	bottom = { 0.06, 0.045, 0.03, 0.92 }, top = { 0.17, 0.13, 0.08, 0.92 },
	edgeOn = { 0.79, 0.64, 0.15, 1 }, edgeOff = { 0.29, 0.23, 0.12, 1 }, edgeHover = { 0.48, 0.38, 0.19, 1 },
	textOn = GOLD, textOff = { 0.78, 0.70, 0.48 },
}

local Row = {}

local function NewRow(parent, name, handlers)
	local row = ns.RowButton.New(parent, name, handlers)

	row.Bg = row:CreateTexture(nil, "BACKGROUND")
	row.Bg:SetAllPoints()
	row.Bg:SetColorTexture(BG[1], BG[2], BG[3], BG[4])

	row.Glow = row:CreateTexture(nil, "BORDER")
	row.Glow:SetAllPoints()
	row.Glow:SetColorTexture(1, 1, 1, 1)
	row.Glow:SetGradient("HORIZONTAL", CreateColor(GOLD[1], GOLD[2], GOLD[3], GLOW_ALPHA), CreateColor(GOLD[1], GOLD[2], GOLD[3], 0))

	row.Accent = row:CreateTexture(nil, "ARTWORK")
	row.Accent:SetPoint("TOPLEFT")
	row.Accent:SetPoint("BOTTOMLEFT")
	row.Accent:SetWidth(ACCENT_WIDTH)
	row.Accent:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)

	row.IconEdge = row:CreateTexture(nil, "ARTWORK", nil, -1)
	row.IconEdge:SetSize(ICON + 2, ICON + 2)
	row.IconEdge:SetPoint("TOPLEFT", PAD - 1, -PAD + 1)
	row.IconEdge:SetColorTexture(0, 0, 0, 0.9)

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(ICON, ICON)
	row.Icon:SetPoint("TOPLEFT", PAD, -PAD)
	row.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	row.Count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	row.Count:SetPoint("BOTTOMRIGHT", row.Icon, "BOTTOMRIGHT", 1, -1)

	-- Hotkey cap outside the row: quiet on idle rows, gold on the lit row.
	row.KeyCap = CreateFrame("Frame", nil, row)
	row.KeyCap:SetSize(KEY_SIZE, KEY_SIZE)
	row.KeyCap:SetPoint("RIGHT", row, "TOPLEFT", -KEY_GAP, -(PAD + ICON / 2))
	row.KeyCap.Rim = ns.Chrome.RoundRect(row.KeyCap, KEY_RADIUS, 0, 0, KEY_RIM)
	ns.Chrome.RoundRect(row.KeyCap, KEY_RADIUS - 1, 1, 1, KEY_FILL)
	row.Key = row.KeyCap:CreateFontString(nil, "OVERLAY")
	row.Key:SetFont(KEY_FONT, 11, "OUTLINE")
	row.Key:SetAllPoints()
	row.Key:SetJustifyH("CENTER")
	row.Key:SetJustifyV("MIDDLE")

	row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row.Name:SetMaxLines(1)
	row.Name:SetPoint("TOPLEFT", row.Icon, "TOPRIGHT", TEXT_GAP, -1)

	row.Detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.Detail:SetJustifyH("LEFT")
	row.Detail:SetWordWrap(true)
	row.Detail:SetMaxLines(0)
	row.Detail:SetPoint("TOPLEFT", row.Name, "BOTTOMLEFT", 0, -2)

	for k, v in pairs(Row) do row[k] = v end
	row:SetSelected(false)
	return row
end

function Row:Paint(entry, key)
	self.Icon:SetTexture(entry.icon or ns.RowButton.UNKNOWN_ICON)
	self.Icon:SetVertexColor(ns.RowButton.IconTint(entry):GetRGB())
	self.Count:SetText(entry.count > 1 and entry.count or "")
	self.Key:SetText(key or "")
	self.KeyCap:SetShown(key ~= nil)
	self.Name:SetText(entry.name or "")
	self.Name:SetTextColor(ns.RowButton.NameColorObject(entry, GOLD):GetRGB())
	self.Detail:SetTextColor(ns.RowButton.DetailColor(entry):GetRGB())
	self.detailText = entry.detail or ""
end

-- A slim row: a small icon, the name and the count on one line.
local SLIM_ICON, SLIM_PAD, SLIM_COUNT = 16, 3, 22

function Row:SetSlim(slim)
	self.slim = slim
end

-- Move the row's parts to where a slim or a full row has them.
function Row:Arrange()
	local slim = self.slim or false
	if slim == (self.arranged or false) then return end
	self.arranged = slim
	local icon, pad = slim and SLIM_ICON or ICON, slim and SLIM_PAD or PAD
	self.Icon:SetSize(icon, icon)
	self.IconEdge:SetSize(icon + 2, icon + 2)
	self.Detail:SetShown(not slim)
	for _, part in ipairs({ self.Icon, self.IconEdge, self.KeyCap, self.Name, self.Count }) do part:ClearAllPoints() end
	self.IconEdge:SetPoint("TOPLEFT", pad - 1, -pad + 1)
	self.Icon:SetPoint("TOPLEFT", pad, -pad)
	self.KeyCap:SetPoint("RIGHT", self, "TOPLEFT", -KEY_GAP, -(pad + icon / 2))
	if slim then
		self.Name:SetPoint("LEFT", self.Icon, "RIGHT", TEXT_GAP, 0)
		self.Count:SetPoint("RIGHT", -SLIM_PAD - 2, 0)
	else
		self.Name:SetPoint("TOPLEFT", self.Icon, "TOPRIGHT", TEXT_GAP, -1)
		self.Count:SetPoint("BOTTOMRIGHT", self.Icon, "BOTTOMRIGHT", 1, -1)
	end
end

function Row:Fit(width)
	self:Arrange()
	if self.slim then
		local height = SLIM_ICON + SLIM_PAD * 2
		self.Name:SetWidth(width - SLIM_PAD * 2 - SLIM_ICON - TEXT_GAP - SLIM_COUNT)
		self:SetSize(width, height)
		return height
	end
	local textWidth = width - PAD * 2 - ICON - TEXT_GAP
	self.Name:SetWidth(textWidth)
	self.Detail:SetWidth(textWidth)
	-- Set the text again: a reused row with the same text keeps its old line breaks otherwise.
	self.Detail:SetText("")
	self.Detail:SetText(self.detailText)
	local textHeight = 1 + self.Name:GetStringHeight() + 2 + self.Detail:GetStringHeight()
	local height = math.max(ICON, textHeight) + PAD * 2
	self:SetSize(width, height)
	return height
end

function Row:SetSelected(selected)
	self.Glow:SetShown(selected)
	self.Accent:SetShown(selected)
	ns.Chrome.SetColor(self.KeyCap.Rim, selected and KEY_RIM_LIT or KEY_RIM)
	local text = selected and GOLD or KEY_TEXT
	self.Key:SetTextColor(text[1], text[2], text[3])
end

ns.Skins.Register("neutral", {
	label = "Neutral",
	metrics = {
		rowWidth = 250, rowGap = 2,
		keySpace = KEY_SIZE + KEY_GAP, keyOutside = true,
		tabHeight = 20, tabGap = 2, tabsGap = 3,
		inset = 0, titleHeight = 0,
		cursorInset = 18, gearSize = 16,
		fold = 0.25, slideX = 0,
	},
	gear = { idle = { 0.8, 0.8, 0.8 }, hover = GOLD },
	NewRow = NewRow,
	NewTab = function(parent, onClick, onHover) return ns.Chrome.BoxTab(parent, onClick, onHover, TAB) end,
})
