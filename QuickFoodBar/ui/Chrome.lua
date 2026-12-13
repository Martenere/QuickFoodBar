-- Drawing helpers for skins: 1 px borders, rounded rects and a box tab. No colours of its own.
local _, ns = ...

local Chrome = {}
ns.Chrome = Chrome

-- Four 1 px edge textures. Returns them; recolour with Chrome.SetBorder.
function Chrome.Border(frame, color)
	local edges = {}
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = frame:CreateTexture(nil, "BORDER")
		if side == "TOP" or side == "BOTTOM" then
			t:SetPoint(side .. "LEFT")
			t:SetPoint(side .. "RIGHT")
			t:SetHeight(1)
		else
			t:SetPoint("TOP" .. side)
			t:SetPoint("BOTTOM" .. side)
			t:SetWidth(1)
		end
		edges[#edges + 1] = t
	end
	Chrome.SetBorder(edges, color)
	return edges
end

function Chrome.SetBorder(edges, color)
	for _, t in ipairs(edges) do t:SetColorTexture(color[1], color[2], color[3], color[4]) end
end

-- Rounded rectangle from three opaque rects: full width minus the corners, full height minus the
-- corners, and one step between, so each corner is cut in a small stair. inset moves it in (1 for a
-- fill inside a rim). Colours must be opaque: the rects overlap. Recolour with Chrome.SetColor.
-- Change the radius with Chrome.Reshape.
function Chrome.RoundRect(frame, radius, inset, sublevel, color)
	local rects = {}
	for i = 1, 3 do rects[i] = frame:CreateTexture(nil, "BACKGROUND", nil, sublevel) end
	Chrome.Reshape(rects, radius, inset)
	Chrome.SetColor(rects, color)
	return rects
end

function Chrome.Reshape(rects, radius, inset)
	local function Place(t, x, y)
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", x, -y)
		t:SetPoint("BOTTOMRIGHT", -x, y)
	end
	Place(rects[1], inset, inset + radius)
	Place(rects[2], inset + radius, inset)
	Place(rects[3], inset + 1, inset + 1)
	rects[3]:SetShown(radius >= 2)
end

-- Rounded rectangle from five rects that do not overlap (middle band, two rows above, two below),
-- so it can be see-through. Same stair corners as RoundRect; radius >= 2. Colour it with
-- Chrome.SetFade.
function Chrome.SoftRect(frame, radius, sublevel)
	local rects = {}
	-- (point, x, y, relative point 2, x2, y2, height or nil)
	local function Rect(p1, x1, y1, p2, x2, y2, height)
		local t = frame:CreateTexture(nil, "BACKGROUND", nil, sublevel)
		t:SetColorTexture(1, 1, 1, 1)
		t:SetPoint(p1, x1, y1)
		t:SetPoint(p2, x2, y2)
		if height then t:SetHeight(height) end
		rects[#rects + 1] = t
	end
	Rect("TOPLEFT", 0, -radius, "BOTTOMRIGHT", 0, radius) -- middle band, full width
	Rect("TOPLEFT", 1, -1, "TOPRIGHT", -1, -1, radius - 1) -- rows 1..radius-1, 1 px in
	Rect("BOTTOMLEFT", 1, 1, "BOTTOMRIGHT", -1, 1, radius - 1)
	Rect("TOPLEFT", radius, 0, "TOPRIGHT", -radius, 0, 1) -- row 0, `radius` px in
	Rect("BOTTOMLEFT", radius, 0, "BOTTOMRIGHT", -radius, 0, 1)
	return rects
end

-- Colour every rect of a SoftRect with `color` ({ r, g, b }), fading from alpha `left` to `right`.
function Chrome.SetFade(rects, color, left, right)
	local from, to = CreateColor(color[1], color[2], color[3], left), CreateColor(color[1], color[2], color[3], right)
	for _, t in ipairs(rects) do t:SetGradient("HORIZONTAL", from, to) end
end

function Chrome.SetColor(textures, color)
	for _, t in ipairs(textures) do t:SetColorTexture(color[1], color[2], color[3], 1) end
end

local BoxTab = {}

-- Filter tab in a box: "All 6". palette = { bottom, top (fill gradient, with alpha), edgeOn,
-- edgeOff, edgeHover, textOn, textOff, height (optional, default 20) }. Sizes itself to its text.
-- onHover (optional): called when the mouse enters. Used by skins.
function Chrome.BoxTab(parent, onClick, onHover, palette)
	local b = CreateFrame("Button", nil, parent)
	b.palette = palette
	b.Bg = b:CreateTexture(nil, "BACKGROUND")
	b.Bg:SetAllPoints()
	b.Bg:SetColorTexture(1, 1, 1, 1)
	local lo, hi = palette.bottom, palette.top
	b.Bg:SetGradient("VERTICAL", CreateColor(lo[1], lo[2], lo[3], lo[4]), CreateColor(hi[1], hi[2], hi[3], hi[4]))
	b.Edges = Chrome.Border(b, palette.edgeOff)
	b.Label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.Label:SetPoint("LEFT", 8, 0)
	b.Count = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	b.Count:SetPoint("LEFT", b.Label, "RIGHT", 4, 0)
	b:SetScript("OnClick", function(self) onClick(self) end)
	b:SetScript("OnEnter", function(self)
		if onHover then onHover(self) end
		self:ShowState(true)
	end)
	b:SetScript("OnLeave", function(self) self:ShowState(false) end)
	for k, v in pairs(BoxTab) do b[k] = v end
	return b
end

function BoxTab:ShowState(hover)
	local p = self.palette
	Chrome.SetBorder(self.Edges, self.active and p.edgeOn or hover and p.edgeHover or p.edgeOff)
	local text = self.active and p.textOn or p.textOff
	self.Label:SetTextColor(text[1], text[2], text[3])
end

function BoxTab:Set(label, count, active)
	self.Label:SetText(label)
	self.Count:SetText(count and tostring(count) or "")
	self.active = active
	self:ShowState(false)
	local countWidth = count and (self.Count:GetUnboundedStringWidth() + 4) or 0
	self:SetSize(16 + self.Label:GetUnboundedStringWidth() + countWidth, self.palette.height or 20)
end
