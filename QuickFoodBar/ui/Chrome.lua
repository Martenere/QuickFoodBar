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

-- Rounded rectangle that can be see-through: three bands (middle, top and bottom between the
-- corners) and four corners cut from a smooth circle, none overlapping. Colour it with
-- Chrome.SetFade. Cover only part of the width with Chrome.SetSpan.
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
-- Corner pieces: anchor point and the quarter of the circle it shows (texture coordinates).
local CORNERS = {
	{ point = "TOPLEFT", side = "left", coords = { 0, 0.5, 0, 0.5 } },
	{ point = "TOPRIGHT", side = "right", coords = { 0.5, 1, 0, 0.5 } },
	{ point = "BOTTOMLEFT", side = "left", coords = { 0, 0.5, 0.5, 1 } },
	{ point = "BOTTOMRIGHT", side = "right", coords = { 0.5, 1, 0.5, 1 } },
}

function Chrome.SoftRect(frame, radius, sublevel)
	local rects = { radius = radius, corners = {} }
	for i = 1, 3 + #CORNERS do
		rects[i] = frame:CreateTexture(nil, "BACKGROUND", nil, sublevel)
	end
	for i = 1, 3 do rects[i]:SetColorTexture(1, 1, 1, 1) end
	for i, corner in ipairs(CORNERS) do
		rects[3 + i].corner = corner
		rects.corners[i] = rects[3 + i]
	end
	Chrome.SetSpan(rects, 0, 0)
	return rects
end

-- Show `share` (0..1) of a corner's quarter circle, from its inner side (1 = the whole quarter).
local function CornerCoords(corner, share)
	local l, r, t, b = unpack(corner.coords)
	if corner.side == "left" then l = r - (r - l) * share else r = l + (r - l) * share end
	return l, r, t, b
end

-- A corner piece `inset` px in from its side: the part of the quarter circle that lies inside the
-- shape while the inset is under the radius, else a full square (a straight edge).
local function PlaceCorner(t, r, inset)
	local c = t.corner
	t:ClearAllPoints()
	t:SetPoint(c.point, c.side == "left" and inset or -inset, 0)
	if inset < r then
		if t.round ~= true then t:SetTexture(CIRCLE) end
		t.round = true
		t:SetSize(r - inset, r)
		t:SetTexCoord(CornerCoords(c, (r - inset) / r))
	else
		if t.round ~= false then t:SetColorTexture(1, 1, 1, 1) end
		t.round = false
		t:SetSize(r, r)
		t:SetTexCoord(0, 1, 0, 1)
	end
end

-- Place a SoftRect `left` px in from the frame's left edge and `right` px in from its right edge.
-- An inset under the radius cuts into the round corner (its outline stays the shape's outline);
-- a larger one gives a straight edge.
function Chrome.SetSpan(rects, left, right)
	local r = rects.radius
	local function Band(t, p1, x1, y1, p2, x2, y2, height)
		t:ClearAllPoints()
		t:SetPoint(p1, x1, y1)
		t:SetPoint(p2, x2, y2)
		if height then t:SetHeight(height) end
	end
	local bandLeft = left < r and r or left + r -- where the top and bottom bands start and end
	local bandRight = right < r and r or right + r
	Band(rects[1], "TOPLEFT", left, -r, "BOTTOMRIGHT", -right, r) -- middle, full height minus corners
	Band(rects[2], "TOPLEFT", bandLeft, 0, "TOPRIGHT", -bandRight, 0, r) -- between the top corners
	Band(rects[3], "BOTTOMLEFT", bandLeft, 0, "BOTTOMRIGHT", -bandRight, 0, r)
	for _, t in ipairs(rects.corners) do PlaceCorner(t, r, t.corner.side == "left" and left or right) end
	if rects.fade then Chrome.SetFade(rects, unpack(rects.fade)) end
end

-- A bar `width` px wide down the left edge, full height: the left `width` px of a SoftRect with
-- this `radius`, so it follows its round corners exactly. Colour it with Chrome.SetTint.
function Chrome.LeftBar(frame, radius, width, layer, sublevel)
	local middle = frame:CreateTexture(nil, layer, nil, sublevel)
	middle:SetColorTexture(1, 1, 1, 1)
	middle:SetPoint("TOPLEFT", 0, -radius)
	middle:SetPoint("BOTTOMLEFT", 0, radius)
	middle:SetWidth(width)
	local bar = { middle }
	for _, corner in ipairs({ CORNERS[1], CORNERS[3] }) do
		local t = frame:CreateTexture(nil, layer, nil, sublevel)
		t:SetTexture(CIRCLE)
		local l, _, top, bottom = unpack(corner.coords)
		t:SetTexCoord(l, l + 0.5 * width / radius, top, bottom) -- the outer `width` px of the quarter
		t:SetSize(width, radius)
		t:SetPoint(corner.point, 0, 0)
		bar[#bar + 1] = t
	end
	return bar
end

-- Colour every texture of `textures` with `color` ({ r, g, b }), opaque.
function Chrome.SetTint(textures, color)
	for _, t in ipairs(textures) do t:SetVertexColor(color[1], color[2], color[3], 1) end
end

-- Show or hide every piece of a SoftRect.
function Chrome.SetShown(rects, shown)
	for _, t in ipairs(rects) do t:SetShown(shown) end
end

-- Colour a SoftRect with `color` ({ r, g, b }), fading from alpha `left` to `right`. The bands
-- fade; each corner takes the alpha of its side.
function Chrome.SetFade(rects, color, left, right)
	rects.fade = { color, left, right }
	-- Two colour objects per shape, set again on each call: SetSpan calls this on every frame of an
	-- animation.
	rects.from = rects.from or CreateColor(0, 0, 0, 0)
	rects.to = rects.to or CreateColor(0, 0, 0, 0)
	local from, to = rects.from, rects.to
	from:SetRGBA(color[1], color[2], color[3], left)
	to:SetRGBA(color[1], color[2], color[3], right)
	for i = 1, 3 do rects[i]:SetGradient("HORIZONTAL", from, to) end
	for _, t in ipairs(rects.corners) do
		local c = t.corner.side == "left" and from or to
		t:SetGradient("HORIZONTAL", c, c)
	end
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
