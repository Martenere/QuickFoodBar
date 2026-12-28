-- Hypermodern skin: no panel; slim floating see-through rows (clearer to the right) with rounded
-- corners, round icons, white names and, always under the name, the effect as small rounded chips
-- ("72 HP", "+1 Sta", "+5% XP"). A long effect text (no short parts) wraps there instead. The hotkey is a faint number at the far right. One
-- accent colour (cyan unless the player picks another); a segmented tab control. Slides in from the left.
local _, ns = ...

-- The accent colour (cyan by default) is the player's choice (Options.Accent); the hover layer and
-- the sweep's glow are a dark and a light version of it.
local function Accent() return ns.Options.Accent() end
local function Mix(color, toward, share)
	return { color[1] + (toward - color[1]) * share, color[2] + (toward - color[2]) * share,
		color[3] + (toward - color[3]) * share }
end
local ICON, PAD, GAP = 32, 5, 8
local MIN_HEIGHT = 34 -- row height with no text; the icon may fill it
local KEY_WIDTH = 14
local RADIUS = 3 -- chips
local ROW_RADIUS, BAR_WIDTH = 6, 3 -- row and tab corners; the lit row's accent bar along its left edge
-- Row fill: colour, then alpha at the left and right edge.
local BG = { color = { 0.04, 0.04, 0.05 }, left = 0.88, right = 0.3 }
-- Lit row: a blue layer over the row fill. On hover it grows from the left, led by a light glow
-- that fades out as it reaches the right edge.
local LIT = { dark = 0.6, left = 0.35, right = 0.25 } -- accent mixed this share toward black
local SWEEP = { duration = 0.55, light = 0.35, glowAlpha = 0.45, glowWidth = 40 } -- glow: toward white
local KEY_TEXT = { 0.45, 0.45, 0.5 }
local ICON_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- round
local CHIP_HEIGHT, CHIP_PAD, CHIP_GAP, CHIP_MAX_CHARS = 16, 5, 4, 26
-- Chip fill: health green and mana blue, both grey when that resource is full; bonuses amber.
local CHIP_BG = { health = CreateColor(0.09, 0.3, 0.14), mana = CreateColor(0.1, 0.18, 0.32), bonus = CreateColor(0.27, 0.2, 0.05) }
local CHIP_BG_FULL = CreateColor(0.17, 0.17, 0.19)
local CHIP_BONUS_TEXT = CreateColor(1, 0.84, 0.35)

local SEGMENT = { fill = { 0.09, 0.09, 0.11 }, hover = { 0.15, 0.15, 0.18 },
	text = { 0.6, 0.6, 0.65 }, textOn = { 0.03, 0.06, 0.09 } }

-- In letters: other alphabets take several bytes each (UTF-8).
local function Length(text)
	return select(2, text:gsub("[^\128-\191]", ""))
end

-- The entry's effect as chips { text, kind }, or nil when it must show as wrapped text.
local function Chips(entry)
	local parts = entry.effect and not entry.fullText and ns.Effect.Parts(entry.effect)
	for _, part in ipairs(parts or {}) do
		if Length(part.text) > CHIP_MAX_CHARS then return nil end
	end
	return parts or nil
end

local Row = {}

-- The chip's text in the small UI font, sized in pixels for the chip's pixel layer.
local function SetChipFont(chip, k)
	local file, size, flags = "Fonts\\FRIZQT__.TTF", 10, ""
	if GameFontHighlightSmall then file, size, flags = GameFontHighlightSmall:GetFont() end
	size = math.max(1, ns.Chrome.Whole(size * k))
	if file ~= chip.fontFile or size ~= chip.fontSize then
		chip.fontFile, chip.fontSize = file, size
		chip.Text:SetFont(file, size, flags or "")
	end
end

-- The chip in screen pixels (see Chrome.PixelLayer).
local function FitChip(layer, k)
	local chip, whole = layer:GetParent(), ns.Chrome.Whole
	SetChipFont(chip, k)
	local width, height = math.max(3, whole(chip:GetWidth() * k)), math.max(3, whole(CHIP_HEIGHT * k))
	ns.Chrome.SetRound(chip.Bg[1], math.min(whole(RADIUS * k), math.floor((math.min(width, height) - 1) / 2)), 0)
	ns.Chrome.CenterText(chip.Text, layer, width, height)
	return width, height
end

local function NewRow(parent, name, handlers)
	local row = ns.RowButton.New(parent, name, handlers)
	row.Bg = ns.Chrome.SoftRect(row, ROW_RADIUS, 0)
	row.Lit = ns.Chrome.SoftRect(row, ROW_RADIUS, 1)
	row.Glow = row:CreateTexture(nil, "BACKGROUND", nil, 2)
	row.Glow:SetColorTexture(1, 1, 1, 1)
	row.glowFrom, row.glowTo = CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0)

	row.Accent = ns.Chrome.LeftBar(row, ROW_RADIUS, BAR_WIDTH, "ARTWORK")

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(ICON, ICON)
	row.Icon:SetPoint("LEFT", PAD + 3, 0)
	row.Icon:SetTexCoord(0.1, 0.9, 0.1, 0.9) -- crop the light frame drawn into icon art
	-- Round: a separate mask texture over the icon. (Texture:SetMask would follow the crop above and
	-- distort the icon.)
	if row.CreateMaskTexture then
		row.IconMask = row:CreateMaskTexture()
		row.IconMask:SetTexture(ICON_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		row.IconMask:SetAllPoints(row.Icon)
		row.Icon:AddMaskTexture(row.IconMask)
	end

	row.Count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	row.Count:SetPoint("BOTTOMRIGHT", row.Icon, "BOTTOMRIGHT", 2, -2)

	row.Key = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.Key:SetPoint("RIGHT", -6, 0)
	row.Key:SetJustifyH("RIGHT")

	row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row.Name:SetMaxLines(1)

	row.Detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.Detail:SetJustifyH("LEFT")
	row.Detail:SetWordWrap(true)
	row.Detail:SetMaxLines(0)

	row.chips = {}
	for k, v in pairs(Row) do row[k] = v end
	row:SetSelected(false)
	return row
end

function Row:Chip(i)
	local chip = self.chips[i]
	if not chip then
		chip = CreateFrame("Frame", nil, self)
		chip.layer = ns.Chrome.PixelLayer(chip, FitChip)
		chip.Bg = { ns.Chrome.Round(chip.layer, 0) } -- white, tinted per chip
		chip.Text = chip.layer:CreateFontString(nil, "OVERLAY")
		chip.Text:SetShadowColor(0, 0, 0, 1)
		chip.Text:SetShadowOffset(1, -1)
		self.chips[i] = chip
	end
	return chip
end

function Row:Paint(entry, key)
	self.Icon:SetTexture(entry.icon or ns.RowButton.UNKNOWN_ICON)
	self.Icon:SetVertexColor(ns.RowButton.IconTint(entry):GetRGB())
	self.Count:SetText(entry.count > 1 and entry.count or "")
	self.Key:SetText(key or "")
	self.Name:SetText(entry.name or "")
	self.Name:SetTextColor(ns.RowButton.NameColorObject(entry, { 1, 1, 1 }):GetRGB())
	self.parts = not self.slim and Chips(entry) or nil
	for _, chip in ipairs(self.chips) do chip:Hide() end
	self.Detail:Hide()
	if self.parts then
		for i, part in ipairs(self.parts) do
			local chip, kind = self:Chip(i), part.kind
			local k = ns.Chrome.PixelsPer(chip)
			SetChipFont(chip, k)
			chip.Text:SetText(part.text)
			-- Health and mana chips turn grey when that resource is full. The client picks the colour
			-- (health is a secret value), so the colours can be secret: pass them on, never read them.
			local fill, text
			if kind == "bonus" then
				fill, text = CHIP_BG.bonus, CHIP_BONUS_TEXT
			else
				fill = ns.Player.FullColor(kind, CHIP_BG[kind], CHIP_BG_FULL)
				text = ns.Player.FullColor(kind, ns.RowButton.WHITE, ns.RowButton.GREY)
			end
			local r, g, b = fill:GetRGB()
			for _, t in ipairs(chip.Bg) do t:SetVertexColor(r, g, b) end
			chip.Text:SetTextColor(text:GetRGB())
			chip:SetSize(chip.Text:GetUnboundedStringWidth() / k + CHIP_PAD * 2, CHIP_HEIGHT)
			chip:Show()
		end
	elseif not self.slim then
		self.Detail:SetTextColor(ns.RowButton.DetailColor(entry):GetRGB())
		self.detailText = entry.detail or ""
		self.Detail:Show()
	end
end

-- A slim row: a small icon with the count on it, the name and the key on one line.
local SLIM_ICON, SLIM_HEIGHT = 18, 24

function Row:SetSlim(slim)
	self.slim = slim
end

-- The name on top; the chips (wrapping onto more lines when needed) or the wrapped text under it.
function Row:Fit(width)
	local icon = self.slim and SLIM_ICON or ICON
	local left = PAD + 3 + icon + GAP
	local avail = width - left - KEY_WIDTH - PAD
	self.Icon:SetSize(icon, icon)
	self.Name:ClearAllPoints()
	if self.slim then
		self.Name:SetPoint("LEFT", self, "LEFT", left, 0)
		self.Name:SetWidth(avail)
		self:SetSize(width, SLIM_HEIGHT)
		return SLIM_HEIGHT
	end
	self.Name:SetPoint("TOPLEFT", self, "TOPLEFT", left, -PAD)
	self.Name:SetWidth(avail)
	local y = PAD + self.Name:GetStringHeight() + 4
	if self.parts then
		local x = left
		for i = 1, #self.parts do
			local chip = self.chips[i]
			if x > left and x + chip:GetWidth() > left + avail then
				x, y = left, y + CHIP_HEIGHT + 3
			end
			chip:ClearAllPoints()
			chip:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
			x = x + chip:GetWidth() + CHIP_GAP
		end
		y = y + CHIP_HEIGHT
	else
		self.Detail:ClearAllPoints()
		self.Detail:SetPoint("TOPLEFT", self, "TOPLEFT", left, -y)
		self.Detail:SetWidth(avail)
		self.Detail:SetText("")
		self.Detail:SetText(self.detailText)
		y = y + self.Detail:GetStringHeight()
	end
	local height = math.max(MIN_HEIGHT, y + PAD)
	self:SetSize(width, height)
	return height
end

-- Lit: the accent bar takes the row's left edge, and the fill and the hover layer start after it
-- (no grey under the bar's soft edge).
function Row:SetSelected(selected)
	ns.Chrome.SetSpan(self.Bg, selected and BAR_WIDTH or 0, 0)
	ns.Chrome.SetFade(self.Bg, BG.color, BG.left, BG.right)
	self.sweepStarted = selected and GetTime() or nil
	self:SetScript("OnUpdate", selected and self.SweepStep or nil)
	ns.Chrome.SetShown(self.Lit, false)
	self.Glow:Hide()
	ns.Chrome.SetShown(self.Accent, selected)
	local accent = Accent()
	if selected then
		ns.Chrome.SetTint(self.Accent, accent)
		ns.Chrome.SetFade(self.Lit, Mix(accent, 0, LIT.dark), LIT.left, LIT.right)
		self.glowColor = Mix(accent, 1, SWEEP.light)
	end
	local text = selected and accent or KEY_TEXT
	self.Key:SetTextColor(text[1], text[2], text[3])
end

-- One frame of the hover sweep: the lit layer covers the row up to the front, the glow trails it.
function Row:SweepStep()
	local t = ns.Tween.Progress(self.sweepStarted, GetTime(), SWEEP.duration)
	local width = self:GetWidth()
	if t >= 1 or width <= 0 then
		self.sweepStarted = nil
		self:SetScript("OnUpdate", nil)
		ns.Chrome.SetSpan(self.Lit, BAR_WIDTH, 0)
		ns.Chrome.SetShown(self.Lit, true)
		self.Glow:Hide()
		return
	end
	local front = width * (1 - (1 - t) ^ 3) -- px from the left edge; fast start, soft stop
	if front < BAR_WIDTH + ROW_RADIUS * 2 then return end -- too narrow for the round corners
	ns.Chrome.SetSpan(self.Lit, BAR_WIDTH, math.max(0, width - front))
	ns.Chrome.SetShown(self.Lit, true)
	local glow = math.min(SWEEP.glowWidth, front)
	self.Glow:ClearAllPoints()
	self.Glow:SetPoint("TOPRIGHT", self, "TOPLEFT", front, -1)
	self.Glow:SetPoint("BOTTOMRIGHT", self, "BOTTOMLEFT", front, 1)
	self.Glow:SetWidth(glow)
	local c, alpha = self.glowColor, SWEEP.glowAlpha * (1 - t)
	self.glowFrom:SetRGBA(c[1], c[2], c[3], 0)
	self.glowTo:SetRGBA(c[1], c[2], c[3], alpha)
	self.Glow:SetGradient("HORIZONTAL", self.glowFrom, self.glowTo)
	self.Glow:Show()
end

-- Segment of the tab control: filled cyan when active.
local function NewTab(parent, onClick, onHover)
	local b = CreateFrame("Button", nil, parent)
	b.Bg = ns.Chrome.SoftRect(b, ROW_RADIUS, 0) -- smooth corners, like the rows
	b.Label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.Label:SetPoint("LEFT", 10, 0)
	b.Count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.Count:SetPoint("LEFT", b.Label, "RIGHT", 4, 0)
	-- Flat text: the font's drop shadow blurs dark text on the cyan segment.
	b.Label:SetShadowOffset(0, 0)
	b.Count:SetShadowOffset(0, 0)
	local function Show(self, hover)
		ns.Chrome.SetFade(self.Bg, self.active and Accent() or hover and SEGMENT.hover or SEGMENT.fill, 1, 1)
		local c = self.active and SEGMENT.textOn or SEGMENT.text
		self.Label:SetTextColor(c[1], c[2], c[3])
		self.Count:SetTextColor(c[1], c[2], c[3], 0.6)
	end
	b:SetScript("OnClick", function(self) onClick(self) end)
	b:SetScript("OnEnter", function(self)
		if onHover then onHover(self) end
		Show(self, true)
	end)
	b:SetScript("OnLeave", function(self) Show(self, false) end)
	function b:Set(label, count, active)
		self.Label:SetText(label)
		self.Count:SetText(count and tostring(count) or "")
		self.active = active
		Show(self, false)
		local countWidth = count and (self.Count:GetUnboundedStringWidth() + 4) or 0
		self:SetSize(20 + self.Label:GetUnboundedStringWidth() + countWidth, 22)
	end
	return b
end

ns.Skins.Register("hypermodern", {
	label = "Hypermodern",
	metrics = {
		rowWidth = 300, rowGap = 4,
		keySpace = 0, keyOutside = false,
		tabHeight = 22, tabGap = 1, tabsGap = 6,
		inset = 0, titleHeight = 0,
		cursorInset = 20, gearSize = 16,
		fold = 0, slideX = -14,
	},
	-- hover: the accent at the time it is read
	gear = setmetatable({ idle = { 0.55, 0.55, 0.6 } }, { __index = function(_, k) if k == "hover" then return Accent() end end }),
	NewRow = NewRow,
	NewTab = NewTab,
})
