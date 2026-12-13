-- Blizzlike skin: one panel with Blizzard's tooltip border and background and a gold title. Rows
-- have no background, only thin dividers, and light up with the quest log's blue highlight. Icons
-- sit in Blizzard's item slot border with the hotkey in grey at the top right, as on action bars.
-- Boxed tabs with silver rims. Opens with a quick fade.
local _, ns = ...

local G = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
local GOLD = { G.r, G.g, G.b }

local ICON, PAD, TEXT_GAP = 28, 5, 8
local SLOT_SCALE = 64 / 37 -- the item slot art is 64 px with a 37 px hole
local SLOT = "Interface\\Buttons\\UI-Quickslot2"
local HIGHLIGHT = "Interface\\QuestFrame\\UI-QuestTitleHighlight"
local DIVIDER = { 1, 1, 1, 0.08 }
local BORDER = { 0.55, 0.55, 0.55, 1 } -- the tooltip border art is bright; dimmed
local KEY_TEXT, KEY_TEXT_LIT = { 0.6, 0.6, 0.6 }, { 1, 1, 1 }

local TAB = {
	bottom = { 0, 0, 0, 0.85 }, top = { 0.12, 0.12, 0.12, 0.85 },
	edgeOn = { GOLD[1], GOLD[2], GOLD[3], 1 }, edgeOff = { 0.4, 0.4, 0.4, 1 }, edgeHover = { 0.7, 0.7, 0.7, 1 },
	textOn = GOLD, textOff = { 0.75, 0.75, 0.75 },
}

local BACKDROP = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local Row = {}

local function NewRow(parent, name, handlers)
	local row = ns.RowButton.New(parent, name, handlers)

	row.Glow = row:CreateTexture(nil, "BORDER")
	row.Glow:SetAllPoints()
	row.Glow:SetTexture(HIGHLIGHT)
	row.Glow:SetBlendMode("ADD")

	row.Divider = row:CreateTexture(nil, "BORDER")
	row.Divider:SetPoint("BOTTOMLEFT", 2, 0)
	row.Divider:SetPoint("BOTTOMRIGHT", -2, 0)
	row.Divider:SetHeight(1)
	row.Divider:SetColorTexture(DIVIDER[1], DIVIDER[2], DIVIDER[3], DIVIDER[4])

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(ICON, ICON)
	row.Icon:SetPoint("TOPLEFT", PAD, -PAD)

	row.Slot = row:CreateTexture(nil, "OVERLAY")
	row.Slot:SetSize(ICON * SLOT_SCALE, ICON * SLOT_SCALE)
	row.Slot:SetPoint("CENTER", row.Icon, "CENTER")
	row.Slot:SetTexture(SLOT)

	row.Count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	row.Count:SetPoint("BOTTOMRIGHT", row.Icon, "BOTTOMRIGHT", 0, 1)

	row.Key = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	row.Key:SetPoint("TOPRIGHT", row.Icon, "TOPRIGHT", -1, -2)
	row.Key:SetJustifyH("RIGHT")

	row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row.Name:SetMaxLines(1)
	row.Name:SetPoint("TOPLEFT", row.Icon, "TOPRIGHT", TEXT_GAP, 0)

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
	self.Name:SetText(entry.name or "")
	self.Name:SetTextColor(ns.RowButton.NameColorObject(entry, GOLD):GetRGB())
	self.Detail:SetTextColor(ns.RowButton.DetailColor(entry):GetRGB())
	self.detailText = entry.detail or ""
end

function Row:Fit(width)
	local textWidth = width - PAD * 2 - ICON - TEXT_GAP
	self.Name:SetWidth(textWidth)
	self.Detail:SetWidth(textWidth)
	self.Detail:SetText("")
	self.Detail:SetText(self.detailText)
	local textHeight = self.Name:GetStringHeight() + 2 + self.Detail:GetStringHeight()
	local height = math.max(ICON, textHeight) + PAD * 2
	self:SetSize(width, height)
	return height
end

function Row:SetSelected(selected)
	self.Glow:SetShown(selected)
	local text = selected and KEY_TEXT_LIT or KEY_TEXT
	self.Key:SetTextColor(text[1], text[2], text[3])
end

local function NewPanel(frame)
	local panel = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
	panel:SetAllPoints(frame)
	panel:SetFrameLevel(frame:GetFrameLevel())
	panel:SetBackdrop(BACKDROP)
	panel:SetBackdropColor(0, 0, 0, 0.85)
	panel:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], BORDER[4])
	panel.Title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	panel.Title:SetPoint("TOPLEFT", 12, -9)
	function panel:SetTitle(text) self.Title:SetText(text) end
	return panel
end

ns.Skins.Register("blizzlike", {
	label = "Blizzlike",
	metrics = {
		rowWidth = 250, rowGap = 0,
		keySpace = 0, keyOutside = false,
		tabHeight = 20, tabGap = 2, tabsGap = 4,
		inset = 10, titleHeight = 18,
		cursorInset = 19, gearSize = 16,
		fold = 0, slideX = 0,
	},
	gear = { idle = { 1, 1, 1 }, hover = GOLD },
	NewRow = NewRow,
	NewTab = function(parent, onClick, onHover) return ns.Chrome.BoxTab(parent, onClick, onHover, TAB) end,
	NewPanel = NewPanel,
})
