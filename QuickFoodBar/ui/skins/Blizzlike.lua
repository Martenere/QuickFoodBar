-- Blizzlike skin: one panel with Blizzard's tooltip border and background and a gold title. Rows
-- have no background, only thin dividers, and light up with the quest log's blue highlight. Icons
-- sit in Blizzard's item slot border with the hotkey in grey at the top right, as on action bars.
-- Boxed tabs with silver rims. Opens with a quick fade.
--
-- Variants (Options "blizzlikeVariant", set in Settings > Style > Blizzlike look; see
-- Skins.ForStyle): each one changes a few parts of the look toward the client's own windows. Same
-- sizes in all of them.
local _, ns = ...

local G = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
local GOLD = { G.r, G.g, G.b }

local ICON, PAD, TEXT_GAP = 32, 5, 8
local MIN_CONTENT = 28 -- row height without padding when the text is short; the icon may fill more
local SLOT_SCALE = 64 / 37 -- the item slot art is 64 px with a 37 px hole
local SLOT = "Interface\\Buttons\\UI-Quickslot2"
local QUEST_HIGHLIGHT = "Interface\\QuestFrame\\UI-QuestTitleHighlight"
local BUTTON_HIGHLIGHT = "Interface\\Buttons\\ButtonHilight-Square"
local BANNER = "Interface\\DialogFrame\\UI-DialogBox-Header"
local KEY_TEXT, KEY_TEXT_LIT = { 0.6, 0.6, 0.6 }, { 1, 1, 1 }

local TAB = {
	bottom = { 0, 0, 0, 0.85 }, top = { 0.12, 0.12, 0.12, 0.85 },
	edgeOn = { GOLD[1], GOLD[2], GOLD[3], 1 }, edgeOff = { 0.4, 0.4, 0.4, 1 }, edgeHover = { 0.7, 0.7, 0.7, 1 },
	textOn = GOLD, textOff = { 0.75, 0.75, 0.75 },
}

local TOOLTIP_BACKDROP = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

-- The look of each variant; it lists only what differs from `current`. title: "corner" or "banner"
-- (the dialog header art). edgeLine: a 1 px edge in the border colour. highlight: false = none;
-- slotHighlight: light the icon. divider: line under each row. tab: BoxTab palette.
local VARIANTS = {
	current = {
		label = "Blizzlike",
		backdrop = TOOLTIP_BACKDROP, background = { 0.1, 0.1, 0.1, 0.85 },
		border = { 0.55, 0.55, 0.55, 1 }, -- the tooltip border art is bright; dimmed
		title = "corner",
		highlight = { texture = QUEST_HIGHLIGHT, alpha = 0.75 },
		divider = { 1, 1, 1, 0.08 },
		tab = TAB,
	},
	-- The Game Menu and popup dialogs: stone border with gold corners, the title on the gold banner.
	dialog = {
		label = "BlizzlikeDialog",
		backdrop = {
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 24, edgeSize = 24,
			insets = { left = 7, right = 7, top = 7, bottom = 7 },
		},
		background = { 1, 1, 1, 1 }, border = { 1, 1, 1, 1 },
		title = "banner",
		highlight = { texture = QUEST_HIGHLIGHT, alpha = 1 },
		divider = { 1, 1, 1, 0.05 },
		tab = {
			bottom = TAB.bottom, top = TAB.top, edgeOn = TAB.edgeOn,
			edgeOff = { 0.5, 0.45, 0.35, 1 }, edgeHover = { 0.8, 0.7, 0.45, 1 },
			textOn = GOLD, textOff = TAB.textOff,
		},
	},
	-- A real item tooltip: the border at full brightness on the tooltip's dark blue.
	tooltip = {
		label = "BlizzlikeTooltip",
		background = { 0.09, 0.09, 0.19, 0.92 }, border = { 1, 1, 1, 1 },
		highlight = { texture = QUEST_HIGHLIGHT, alpha = 0.7 },
		divider = false,
	},
	-- The main action bar: a plain dark bar with a thin bronze edge, and action button hover: only
	-- the square gold frame on the icon. White names.
	actionbar = {
		label = "BlizzlikeActionBar",
		backdrop = { bgFile = "Interface\\Buttons\\WHITE8X8" },
		background = { 0.08, 0.07, 0.06, 0.95 }, border = { 0.42, 0.34, 0.2, 1 },
		edgeLine = true,
		highlight = false,
		slotHighlight = true,
		divider = false,
		nameColor = { 1, 1, 1 },
		tab = {
			bottom = { 0.06, 0.04, 0.02, 0.9 }, top = { 0.2, 0.15, 0.08, 0.9 }, edgeOn = TAB.edgeOn,
			edgeOff = { 0.45, 0.38, 0.25, 1 }, edgeHover = { 0.75, 0.62, 0.35, 1 },
			textOn = GOLD, textOff = { 0.85, 0.8, 0.7 },
		},
	},
}
local VARIANT_ORDER = { "current", "dialog", "tooltip", "actionbar" }

local Row = {}

local function NewRow(V, parent, name, handlers)
	local row = ns.RowButton.New(parent, name, handlers)
	row.V = V

	row.Glow = row:CreateTexture(nil, "BORDER")
	row.Glow:SetAllPoints()
	local h = V.highlight
	if not h then
		row.Glow:Hide()
	elseif h.texture then
		row.Glow:SetTexture(h.texture)
		row.Glow:SetBlendMode("ADD")
		row.Glow:SetAlpha(h.alpha)
	else
		row.Glow:SetColorTexture(h.color[1], h.color[2], h.color[3], h.alpha)
	end

	row.Divider = row:CreateTexture(nil, "BORDER")
	row.Divider:SetPoint("BOTTOMLEFT", 2, 0)
	row.Divider:SetPoint("BOTTOMRIGHT", -2, 0)
	row.Divider:SetHeight(1)
	if V.divider then
		row.Divider:SetColorTexture(V.divider[1], V.divider[2], V.divider[3], V.divider[4])
	else
		row.Divider:Hide()
	end

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(ICON, ICON)
	row.Icon:SetPoint("TOPLEFT", PAD, -PAD)

	row.Slot = row:CreateTexture(nil, "OVERLAY")
	row.Slot:SetSize(ICON * SLOT_SCALE, ICON * SLOT_SCALE)
	row.Slot:SetPoint("CENTER", row.Icon, "CENTER")
	row.Slot:SetTexture(SLOT)

	if V.slotHighlight then
		row.SlotGlow = row:CreateTexture(nil, "OVERLAY")
		row.SlotGlow:SetAllPoints(row.Icon)
		row.SlotGlow:SetTexture(BUTTON_HIGHLIGHT)
		row.SlotGlow:SetBlendMode("ADD")
	end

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
	self.entry = entry
	self:PaintName()
	self.Detail:SetTextColor(ns.RowButton.DetailColor(entry):GetRGB())
	self.detailText = entry.detail or ""
end

-- A slim row: the key, a small icon, the name and the count on one line.
local SLIM_ICON, SLIM_PAD, SLIM_KEY, SLIM_COUNT = 16, 3, 12, 22

function Row:SetSlim(slim)
	self.slim = slim
end

-- Move the row's parts to where a slim or a full row has them.
function Row:Arrange()
	local slim = self.slim or false
	if slim == (self.arranged or false) then return end
	self.arranged = slim
	local icon = slim and SLIM_ICON or ICON
	self.Icon:SetSize(icon, icon)
	self.Slot:SetShown(not slim) -- the slot border is drawn for a full icon
	self.Detail:SetShown(not slim)
	for _, part in ipairs({ self.Icon, self.Name, self.Count, self.Key }) do part:ClearAllPoints() end
	if slim then
		self.Icon:SetPoint("LEFT", SLIM_PAD + SLIM_KEY, 0)
		self.Key:SetPoint("RIGHT", self.Icon, "LEFT", -3, 0)
		self.Name:SetPoint("LEFT", self.Icon, "RIGHT", TEXT_GAP, 0)
		self.Count:SetPoint("RIGHT", -SLIM_PAD - 2, 0)
	else
		self.Icon:SetPoint("TOPLEFT", PAD, -PAD)
		self.Count:SetPoint("BOTTOMRIGHT", self.Icon, "BOTTOMRIGHT", 0, 1)
		self.Key:SetPoint("TOPRIGHT", self.Icon, "TOPRIGHT", -1, -2)
		self.Name:SetPoint("TOPLEFT", self.Icon, "TOPRIGHT", TEXT_GAP, 0)
	end
end

function Row:Fit(width)
	self:Arrange()
	if self.slim then
		local height = SLIM_ICON + SLIM_PAD * 2
		self.Name:SetWidth(width - SLIM_PAD * 2 - SLIM_KEY - SLIM_ICON - TEXT_GAP - SLIM_COUNT)
		self:SetSize(width, height)
		return height
	end
	local textWidth = width - PAD * 2 - ICON - TEXT_GAP
	self.Name:SetWidth(textWidth)
	self.Detail:SetWidth(textWidth)
	self.Detail:SetText("")
	self.Detail:SetText(self.detailText)
	local textHeight = self.Name:GetStringHeight() + 2 + self.Detail:GetStringHeight()
	local height = math.max(MIN_CONTENT, textHeight) + PAD * 2
	self:SetSize(width, height)
	return height
end

-- Names with a variant colour turn gold when lit.
function Row:PaintName()
	if not self.entry then return end
	local color = self.V.nameColor and not self.selected and self.V.nameColor or GOLD
	self.Name:SetTextColor(ns.RowButton.NameColorObject(self.entry, color):GetRGB())
end

function Row:SetSelected(selected)
	self.selected = selected
	self.Glow:SetShown(selected and self.V.highlight and true or false)
	if self.SlotGlow then self.SlotGlow:SetShown(selected) end
	self:PaintName()
	local text = selected and KEY_TEXT_LIT or KEY_TEXT
	self.Key:SetTextColor(text[1], text[2], text[3])
end

local function NewPanel(V, frame)
	local panel = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
	panel:SetAllPoints(frame)
	panel:SetFrameLevel(frame:GetFrameLevel())
	panel:SetBackdrop(V.backdrop)
	local bg, border = V.background, V.border
	panel:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
	panel:SetBackdropBorderColor(border[1], border[2], border[3], border[4])
	if V.edgeLine then ns.Chrome.Border(panel, border) end
	panel.Title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	if V.title == "banner" then
		-- The banner art is 256 x 64 with the gold band in its upper middle; it sits over the top edge.
		panel.Banner = panel:CreateTexture(nil, "ARTWORK")
		panel.Banner:SetTexture(BANNER)
		panel.Banner:SetSize(256, 64)
		panel.Banner:SetPoint("TOP", 0, 12)
		panel.Title:SetPoint("TOP", panel.Banner, "TOP", 0, -14)
	else
		panel.Title:SetPoint("TOPLEFT", 12, -9)
	end
	function panel:SetTitle(text) self.Title:SetText(text) end
	return panel
end

local METRICS = {
	rowWidth = 250, rowGap = 0,
	keySpace = 0, keyOutside = false,
	tabHeight = 20, tabGap = 2, tabsGap = 4,
	inset = 10, titleHeight = 18,
	cursorInset = 19, gearSize = 16,
	fold = 0, slideX = 0,
}

-- `current` is the "blizzlike" skin; the others register as "blizzlike_<variant>".
for _, key in ipairs(VARIANT_ORDER) do
	local V = VARIANTS[key]
	if key ~= "current" then setmetatable(V, { __index = VARIANTS.current }) end
	ns.Skins.Register(key == "current" and "blizzlike" or "blizzlike_" .. key, {
		label = V.label,
		metrics = METRICS,
		gear = { idle = { 1, 1, 1 }, hover = GOLD },
		NewRow = function(...) return NewRow(V, ...) end,
		NewTab = function(parent, onClick, onHover) return ns.Chrome.BoxTab(parent, onClick, onHover, V.tab) end,
		NewPanel = function(frame) return NewPanel(V, frame) end,
	})
end
