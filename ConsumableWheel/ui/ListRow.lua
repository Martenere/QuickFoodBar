-- One list row: icon with stack count, name on top (gold, or its item quality colour above common),
-- effect text below: green when it gives a bonus (stats, experience), grey when it would be wasted
-- (health/mana already full), else white. An optional hotkey cap sits outside the row on its left.
-- The lit row gets the theme's glow (and accent bar). Colours and shapes come from the theme (see
-- Theme); Row:ApplyTheme switches it.
--
-- The row is a secure action button: a left-click, on release, uses the item. Change rows only out
-- of combat.
local _, ns = ...

local ListRow = {}
ns.ListRow = ListRow

ListRow.ICON = 30
ListRow.PAD = 4
ListRow.TEXT_GAP = 7
ListRow.KEY_WIDTH, ListRow.KEY_HEIGHT = 17, 17 -- odd, so the number has a middle pixel -- hotkey cap, outside the row on its left
ListRow.KEY_GAP = 4
ListRow.KEY_SPACE = ListRow.KEY_WIDTH + ListRow.KEY_GAP -- room the cap takes left of the row

local GREEN = GREEN_FONT_COLOR or CreateColor(0.1, 1, 0.1)
local WHITE = HIGHLIGHT_FONT_COLOR or CreateColor(1, 1, 1)
local GREY = GRAY_FONT_COLOR or CreateColor(0.5, 0.5, 0.5)
local COMMON = 1
local UNKNOWN_ICON = 134400
local KEY_FONT = NumberFontNormal and NumberFontNormal:GetFont() or "Fonts\\ARIALN.TTF" -- action bar digits
local KEY_FONT_SIZE = 11

local Row = {}

-- Common items in the theme's name colour; other qualities in their own colour.
local function NameColor(theme, quality)
	if quality == nil or quality == COMMON then return theme.nameCommon[1], theme.nameCommon[2], theme.nameCommon[3] end
	if C_Item and C_Item.GetItemQualityColor then
		local r, g, b = C_Item.GetItemQualityColor(quality)
		if r then return r, g, b end
	end
	return 1, 1, 1
end

-- name: global frame name (key bindings click rows by name).
-- handlers: { OnClick(row), OnEnter(row), OnLeave(row) }. theme: from Theme (default if nil).
function ListRow.New(parent, name, handlers, theme)
	local row = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
	row:RegisterForClicks("LeftButtonUp")
	row:SetAttribute("useOnKeyDown", false)
	row:SetAttribute("type1", "item")
	row:SetScript("PostClick", function(self) handlers.OnClick(self) end)
	row:SetScript("OnEnter", function(self) handlers.OnEnter(self) end)
	row:SetScript("OnLeave", function(self) handlers.OnLeave(self) end)
	local pad, icon = ListRow.PAD, ListRow.ICON

	row.Bg = row:CreateTexture(nil, "BACKGROUND")
	row.Bg:SetAllPoints()

	row.Glow = row:CreateTexture(nil, "BORDER")
	row.Glow:SetAllPoints()

	row.Accent = row:CreateTexture(nil, "ARTWORK")
	row.Accent:SetPoint("TOPLEFT")
	row.Accent:SetPoint("BOTTOMLEFT")

	row.IconEdge = row:CreateTexture(nil, "ARTWORK", nil, -1)
	row.IconEdge:SetSize(icon + 2, icon + 2)
	row.IconEdge:SetPoint("TOPLEFT", pad - 1, -pad + 1)

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(icon, icon)
	row.Icon:SetPoint("TOPLEFT", pad, -pad)
	row.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	row.Count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	row.Count:SetPoint("BOTTOMRIGHT", row.Icon, "BOTTOMRIGHT", 1, -1)

	-- Hotkey cap: a key with a rim and a bold number. Quiet on idle rows; on the lit row the rim and
	-- number light up, so the key and the row read as one.
	row.KeyCap = CreateFrame("Frame", nil, row)
	row.KeyCap:SetSize(ListRow.KEY_WIDTH, ListRow.KEY_HEIGHT)
	row.KeyCap:SetPoint("RIGHT", row, "TOPLEFT", -ListRow.KEY_GAP, -(pad + icon / 2))
	row.KeyCap.Rim = ns.Chrome.RoundRect(row.KeyCap, 0, 0, 0, { 0, 0, 0 })
	row.KeyCap.Fill = ns.Chrome.RoundRect(row.KeyCap, 0, 1, 1, { 0, 0, 0 })
	row.Key = row.KeyCap:CreateFontString(nil, "OVERLAY")
	row.Key:SetFont(KEY_FONT, KEY_FONT_SIZE, "OUTLINE")
	row.Key:SetAllPoints() -- centred in the cap both ways
	row.Key:SetJustifyH("CENTER")
	row.Key:SetJustifyV("MIDDLE")

	row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row.Name:SetMaxLines(1)
	row.Name:SetPoint("TOPLEFT", row.Icon, "TOPRIGHT", ListRow.TEXT_GAP, -1)

	row.Detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.Detail:SetJustifyH("LEFT")
	row.Detail:SetWordWrap(true)
	row.Detail:SetMaxLines(0)
	row.Detail:SetPoint("TOPLEFT", row.Name, "BOTTOMLEFT", 0, -2)

	for k, v in pairs(Row) do row[k] = v end
	row:ApplyTheme(theme or ns.Theme.Get())
	return row
end

function Row:ApplyTheme(theme)
	self.theme = theme
	local bg, edge, key = theme.rowBg, theme.iconEdge, theme.key
	self.Bg:SetColorTexture(bg[1], bg[2], bg[3], bg[4])
	self.IconEdge:SetColorTexture(edge[1], edge[2], edge[3], edge[4])
	local glow = theme.glow
	if glow.texture then
		self.Glow:SetTexture(glow.texture)
		self.Glow:SetBlendMode("ADD")
		self.Glow:SetVertexColor(1, 1, 1, glow.alpha)
	else
		local c = glow.color
		self.Glow:SetColorTexture(1, 1, 1, 1)
		self.Glow:SetBlendMode("BLEND")
		self.Glow:SetVertexColor(1, 1, 1, 1)
		self.Glow:SetGradient("HORIZONTAL", CreateColor(c[1], c[2], c[3], glow.alpha), CreateColor(c[1], c[2], c[3], 0))
	end
	if theme.accent then
		self.Accent:SetWidth(theme.accentWidth)
		self.Accent:SetColorTexture(theme.accent[1], theme.accent[2], theme.accent[3], 1)
	end
	ns.Chrome.Reshape(self.KeyCap.Rim, key.radius, 0)
	ns.Chrome.Reshape(self.KeyCap.Fill, math.max(key.radius - 1, 0), 1)
	ns.Chrome.SetColor(self.KeyCap.Fill, key.fill)
	if self.entry then self.Name:SetTextColor(NameColor(theme, self.entry.quality)) end
	self:SetSelected(false)
end

-- key: hotkey shown on a key cap outside the row, left of it ("1".."9"), or nil for no cap.
-- The icons line up either way.
function Row:SetEntry(entry, key)
	self.entry = entry
	self:SetAttribute("item", "item:" .. entry.itemID)
	self.Icon:SetTexture(entry.icon or UNKNOWN_ICON)
	self.Count:SetText(entry.count > 1 and entry.count or "")
	self.Key:SetText(key or "")
	self.KeyCap:SetShown(key ~= nil)
	self.Name:SetText(entry.name or "")
	self.Name:SetTextColor(NameColor(self.theme, entry.quality))
	-- The colour can be secret (see Player.FullColor): pass it on, never read it.
	local color = entry.bonus and GREEN or entry.resource and ns.Player.FullColor(entry.resource, WHITE, GREY) or WHITE
	self.Detail:SetTextColor(color:GetRGB())
	self.detailText = entry.detail or ""
end

-- Size the row to `width`; the effect text wraps. Returns the height.
function Row:Fit(width)
	local pad, icon = ListRow.PAD, ListRow.ICON
	local textWidth = width - pad * 2 - icon - ListRow.TEXT_GAP
	self.Name:SetWidth(textWidth)
	self.Detail:SetWidth(textWidth)
	-- Set the text again: a reused row with the same text keeps its old line breaks otherwise.
	self.Detail:SetText("")
	self.Detail:SetText(self.detailText)
	local textHeight = 1 + self.Name:GetStringHeight() + 2 + self.Detail:GetStringHeight()
	local height = math.max(icon, textHeight) + pad * 2
	self:SetSize(width, height)
	return height
end

-- rightCloses: also take right-clicks, which use nothing (the view closes the list on them).
function Row:SetRightClickCloses(rightCloses)
	if rightCloses then self:RegisterForClicks("LeftButtonUp", "RightButtonUp") else self:RegisterForClicks("LeftButtonUp") end
end

function Row:SetSelected(selected)
	local key = self.theme.key
	self.Glow:SetShown(selected)
	self.Accent:SetShown(selected and self.theme.accent ~= nil)
	ns.Chrome.SetColor(self.KeyCap.Rim, selected and key.rimLit or key.rim)
	local text = selected and key.textLit or key.text
	self.Key:SetTextColor(text[1], text[2], text[3])
end
