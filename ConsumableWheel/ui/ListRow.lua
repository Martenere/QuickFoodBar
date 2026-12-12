-- One list row: icon with stack count, name on top (gold, or its item quality colour above common),
-- effect text below: green when it gives a bonus (stats, experience), grey when it would be wasted
-- (health/mana already full), else white. An optional hotkey cap sits outside the row on its left.
-- The lit row gets a gold bar and a gold glow that fades out to the right.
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

local BG_COLOR = { 0.08, 0.06, 0.04, 0.55 }
local GLOW_ALPHA = 0.3
local ACCENT_WIDTH = 2
local GREEN = GREEN_FONT_COLOR or CreateColor(0.1, 1, 0.1)
local WHITE = HIGHLIGHT_FONT_COLOR or CreateColor(1, 1, 1)
local GREY = GRAY_FONT_COLOR or CreateColor(0.5, 0.5, 0.5)
local GOLD = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
local COMMON = 1
local UNKNOWN_ICON = 134400
local KEY_RADIUS = 3
local KEY_FILL = { 0.07, 0.06, 0.05 } -- opaque: see Chrome.RoundRect
local KEY_RIM = { 0.27, 0.25, 0.22 }
local KEY_RIM_LIT = { GOLD.r * 0.9, GOLD.g * 0.9, GOLD.b * 0.9 }
local KEY_FONT = NumberFontNormal and NumberFontNormal:GetFont() or "Fonts\\ARIALN.TTF" -- action bar digits
local KEY_FONT_SIZE = 11
local KEY_TEXT = { 0.8, 0.8, 0.78 }

local Row = {}

local function NameColor(quality)
	if quality == nil or quality == COMMON then return GOLD.r, GOLD.g, GOLD.b end
	if C_Item and C_Item.GetItemQualityColor then
		local r, g, b = C_Item.GetItemQualityColor(quality)
		if r then return r, g, b end
	end
	return 1, 1, 1
end

-- name: global frame name (key bindings click rows by name).
-- handlers: { OnClick(row), OnEnter(row), OnLeave(row) }
function ListRow.New(parent, name, handlers)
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

	row.IconEdge = row:CreateTexture(nil, "ARTWORK", nil, -1)
	row.IconEdge:SetSize(icon + 2, icon + 2)
	row.IconEdge:SetPoint("TOPLEFT", pad - 1, -pad + 1)
	row.IconEdge:SetColorTexture(0, 0, 0, 0.9)

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(icon, icon)
	row.Icon:SetPoint("TOPLEFT", pad, -pad)
	row.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	row.Count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	row.Count:SetPoint("BOTTOMRIGHT", row.Icon, "BOTTOMRIGHT", 1, -1)

	-- Hotkey cap: a dark rounded key with a thin rim and a bold number. Quiet on idle rows; on the
	-- lit row the rim and number turn gold, so the key and the row read as one.
	row.KeyCap = CreateFrame("Frame", nil, row)
	row.KeyCap:SetSize(ListRow.KEY_WIDTH, ListRow.KEY_HEIGHT)
	row.KeyCap:SetPoint("RIGHT", row, "TOPLEFT", -ListRow.KEY_GAP, -(pad + icon / 2))
	row.KeyCap.Rim = ns.Chrome.RoundRect(row.KeyCap, KEY_RADIUS, 0, 0, KEY_RIM)
	ns.Chrome.RoundRect(row.KeyCap, KEY_RADIUS - 1, 1, 1, KEY_FILL)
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
	row:SetSelected(false)
	return row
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
	self.Name:SetTextColor(NameColor(entry.quality))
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

-- right: the right button uses the item and a left click does nothing secure (Press once); else
-- the left button uses it.
function Row:SetUseButton(right)
	if right then
		self:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		self:SetAttribute("type1", nil)
		self:SetAttribute("type2", "item")
	else
		self:RegisterForClicks("LeftButtonUp")
		self:SetAttribute("type1", "item")
		self:SetAttribute("type2", nil)
	end
end

function Row:SetSelected(selected)
	self.Glow:SetShown(selected)
	self.Accent:SetShown(selected)
	ns.Chrome.SetColor(self.KeyCap.Rim, selected and KEY_RIM_LIT or KEY_RIM)
	if selected then
		self.Key:SetTextColor(GOLD.r, GOLD.g, GOLD.b)
	else
		self.Key:SetTextColor(KEY_TEXT[1], KEY_TEXT[2], KEY_TEXT[3])
	end
end
