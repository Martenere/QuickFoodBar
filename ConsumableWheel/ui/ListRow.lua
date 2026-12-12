-- One list row: dark background, icon with stack count, name in gold (or its item quality colour
-- above common), effect text in white, tooltip green when it gives a bonus (stats, experience), or
-- grey when it would be wasted (health/mana already full). The lit row gets a gold bar and a gold
-- glow that fades out to the right.
--
-- The row is a secure action button: a left-click, on release, uses the item. Change rows only out
-- of combat.
local _, ns = ...

local ListRow = {}
ns.ListRow = ListRow

ListRow.ICON = 24
ListRow.PAD = 3
ListRow.NAME_WIDTH = 150
ListRow.COLUMN_GAP = 8
ListRow.DETAIL_MIN, ListRow.DETAIL_MAX = 80, 260 -- effect column; longer text wraps

local BG_COLOR = { 0.08, 0.06, 0.04, 0.45 } -- muted warm brown
local GLOW_ALPHA = 0.28 -- at the left edge; fades to 0 at the right
local ACCENT_WIDTH = 2
local GREEN = GREEN_FONT_COLOR or CreateColor(0.1, 1, 0.1)
local WHITE = HIGHLIGHT_FONT_COLOR or CreateColor(1, 1, 1)
local GREY = GRAY_FONT_COLOR or CreateColor(0.5, 0.5, 0.5)
local GOLD = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
local COMMON = 1
local UNKNOWN_ICON = 134400

local Row = {}

function ListRow.Width(detailWidth)
	return ListRow.PAD * 2 + ListRow.ICON + ListRow.COLUMN_GAP * 2 + ListRow.NAME_WIDTH + detailWidth
end

-- Common items in Blizzard's gold; other qualities in their own colour.
local function NameColor(quality)
	if quality == nil or quality == COMMON then return GOLD.r, GOLD.g, GOLD.b end
	if C_Item.GetItemQualityColor then
		local r, g, b = C_Item.GetItemQualityColor(quality)
		if r then return r, g, b end
	end
	return 1, 1, 1
end

-- handlers: { OnUse(row), OnEnter(row), OnLeave(row) }. The row is lit by the view from
-- OnEnter/OnLeave, so the lit row is always the row a click goes to.
function ListRow.New(parent, handlers)
	local row = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
	row:RegisterForClicks("LeftButtonUp")
	row:SetAttribute("useOnKeyDown", false) -- act on release: slide off the row to cancel
	row:SetAttribute("type1", "item")
	row:SetScript("PostClick", function(self) handlers.OnUse(self) end)
	row:SetScript("OnEnter", function(self) handlers.OnEnter(self) end)
	row:SetScript("OnLeave", function(self) handlers.OnLeave(self) end)
	local pad, icon = ListRow.PAD, ListRow.ICON

	row.Bg = row:CreateTexture(nil, "BACKGROUND")
	row.Bg:SetAllPoints()
	row.Bg:SetColorTexture(BG_COLOR[1], BG_COLOR[2], BG_COLOR[3], BG_COLOR[4])

	row.Glow = row:CreateTexture(nil, "BORDER")
	row.Glow:SetAllPoints()
	row.Glow:SetColorTexture(1, 1, 1, 1)
	row.Glow:SetGradient("HORIZONTAL", CreateColor(GOLD.r, GOLD.g, GOLD.b, GLOW_ALPHA), CreateColor(GOLD.r, GOLD.g, GOLD.b, 0))

	row.Accent = row:CreateTexture(nil, "ARTWORK")
	row.Accent:SetPoint("TOPLEFT")
	row.Accent:SetPoint("BOTTOMLEFT")
	row.Accent:SetWidth(ACCENT_WIDTH)
	row.Accent:SetColorTexture(GOLD.r, GOLD.g, GOLD.b, 1)

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(icon, icon)
	row.Icon:SetPoint("TOPLEFT", pad, -pad)
	row.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	row.Count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	row.Count:SetPoint("BOTTOMRIGHT", row.Icon, "BOTTOMRIGHT", 1, -1)

	row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row.Name:SetWidth(ListRow.NAME_WIDTH)
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row.Name:SetMaxLines(1)
	row.Name:SetPoint("LEFT", row.Icon, "RIGHT", ListRow.COLUMN_GAP, 0)

	row.Detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.Detail:SetJustifyH("LEFT")
	row.Detail:SetWordWrap(true)
	row.Detail:SetMaxLines(0)

	for k, v in pairs(Row) do row[k] = v end
	row:SetSelected(false)
	return row
end

-- Fill the row. Returns the width the effect text needs on one line.
function Row:SetEntry(entry)
	self:SetAttribute("item", "item:" .. entry.itemID)
	self.Icon:SetTexture(entry.icon or UNKNOWN_ICON)
	self.Count:SetText(entry.count > 1 and entry.count or "")
	self.Name:SetText(entry.name or "")
	self.Name:SetTextColor(NameColor(entry.quality))
	-- Grey when the resource is full. The client picks it (health can be secret), so the colour can
	-- be secret: pass it on, never read it.
	local color = entry.bonus and GREEN or entry.resource and ns.Player.FullColor(entry.resource, WHITE, GREY) or WHITE
	self.Detail:SetTextColor(color:GetRGB())
	self.detailText = entry.detail or ""
	self.Detail:SetText(self.detailText)
	return self.Detail:GetUnboundedStringWidth()
end

-- Size the row for an effect column of `detailWidth`; the text wraps to fit. Returns the row height.
function Row:Fit(detailWidth)
	local pad, icon = ListRow.PAD, ListRow.ICON
	-- The first effect line is level with the name; more lines go down.
	local _, fontSize = self.Detail:GetFont()
	local detailTop = pad + (icon - (fontSize or 10)) / 2
	self.Detail:ClearAllPoints()
	self.Detail:SetPoint("TOPLEFT", self, "TOPLEFT", pad + icon + ListRow.COLUMN_GAP * 2 + ListRow.NAME_WIDTH, -detailTop)
	self.Detail:SetWidth(detailWidth)
	-- Set the text again: a reused row with the same text keeps its old line breaks otherwise.
	self.Detail:SetText("")
	self.Detail:SetText(self.detailText)

	local height = math.max(icon + pad * 2, detailTop + self.Detail:GetStringHeight() + pad)
	self:SetSize(ListRow.Width(detailWidth), height)
	return height
end

function Row:SetSelected(selected)
	self.Glow:SetShown(selected)
	self.Accent:SetShown(selected)
end
