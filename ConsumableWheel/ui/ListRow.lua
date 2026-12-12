-- One list row: icon with stack count, item name, effect text. Dark background; gold when selected.
local _, ns = ...

local ListRow = {}
ns.ListRow = ListRow

ListRow.ICON = 32
ListRow.PAD = 6
ListRow.NAME_WIDTH = 150
ListRow.COLUMN_GAP = 10
ListRow.DETAIL_WIDTH_SHORT, ListRow.DETAIL_WIDTH_FULL = 140, 260

local BG_COLOR = { 0, 0, 0, 0.72 }
local LIT_COLOR = { 1, 0.82, 0.25 } -- gold
local LIT_ALPHA, ACCENT_WIDTH = 0.16, 2
local DETAIL_COLOR = { 0.45, 0.85, 0.45 } -- muted tooltip green
local TEXT_ALPHA_IDLE, TEXT_ALPHA_SELECTED = 0.8, 1
local UNKNOWN_ICON = 134400

local Row = {}

function ListRow.Width(full)
	local detail = full and ListRow.DETAIL_WIDTH_FULL or ListRow.DETAIL_WIDTH_SHORT
	return ListRow.PAD * 2 + ListRow.ICON + ListRow.COLUMN_GAP * 2 + ListRow.NAME_WIDTH + detail
end

function ListRow.New(parent)
	local row = CreateFrame("Frame", nil, parent)
	local pad, icon = ListRow.PAD, ListRow.ICON

	row.Bg = row:CreateTexture(nil, "BACKGROUND")
	row.Bg:SetAllPoints()
	row.Bg:SetColorTexture(BG_COLOR[1], BG_COLOR[2], BG_COLOR[3], BG_COLOR[4])

	row.Lit = row:CreateTexture(nil, "BORDER")
	row.Lit:SetAllPoints()
	row.Lit:SetColorTexture(LIT_COLOR[1], LIT_COLOR[2], LIT_COLOR[3], LIT_ALPHA)

	row.Accent = row:CreateTexture(nil, "ARTWORK")
	row.Accent:SetPoint("TOPLEFT")
	row.Accent:SetPoint("BOTTOMLEFT")
	row.Accent:SetWidth(ACCENT_WIDTH)
	row.Accent:SetColorTexture(LIT_COLOR[1], LIT_COLOR[2], LIT_COLOR[3], 1)

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(icon, icon)
	row.Icon:SetPoint("TOPLEFT", pad, -pad)
	row.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	row.Count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	row.Count:SetPoint("BOTTOMRIGHT", row.Icon, "BOTTOMRIGHT", -1, 1)

	row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.Name:SetWidth(ListRow.NAME_WIDTH)
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row.Name:SetMaxLines(1)
	row.Name:SetPoint("LEFT", row.Icon, "RIGHT", ListRow.COLUMN_GAP, 0)

	row.Detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.Detail:SetJustifyH("LEFT")
	row.Detail:SetTextColor(DETAIL_COLOR[1], DETAIL_COLOR[2], DETAIL_COLOR[3])

	for k, v in pairs(Row) do row[k] = v end
	row:SetSelected(false)
	return row
end

-- Fill the row and size it. full: the detail is the whole effect text, wrapped; else one line.
-- Returns the row height.
function Row:SetEntry(entry, full)
	local pad, icon = ListRow.PAD, ListRow.ICON
	self.Icon:SetTexture(entry.icon or UNKNOWN_ICON)
	self.Count:SetText(entry.count > 1 and entry.count or "")
	self.Name:SetText(entry.name or "")

	-- The first detail line is level with the name; more lines go down.
	local _, fontSize = self.Detail:GetFont()
	local detailTop = pad + (icon - (fontSize or 10)) / 2
	self.Detail:ClearAllPoints()
	self.Detail:SetPoint("TOPLEFT", self, "TOPLEFT", pad + icon + ListRow.COLUMN_GAP * 2 + ListRow.NAME_WIDTH, -detailTop)
	self.Detail:SetWidth(full and ListRow.DETAIL_WIDTH_FULL or ListRow.DETAIL_WIDTH_SHORT)
	self.Detail:SetWordWrap(full)
	self.Detail:SetMaxLines(full and 0 or 1)
	self.Detail:SetText(entry.detail or "")

	local height = math.max(icon + pad * 2, detailTop + self.Detail:GetStringHeight() + pad)
	self:SetSize(ListRow.Width(full), height)
	return height
end

function Row:SetSelected(selected)
	self.Lit:SetShown(selected)
	self.Accent:SetShown(selected)
	local alpha = selected and TEXT_ALPHA_SELECTED or TEXT_ALPHA_IDLE
	self.Name:SetAlpha(alpha)
	self.Detail:SetAlpha(alpha)
end
