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

function Row:Fit(width)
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
