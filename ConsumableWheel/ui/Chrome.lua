-- Small non-secure parts around the rows: 1 px borders, rounded rects and filter tabs. Colours come
-- from the active theme (see Theme).
local _, ns = ...

local Chrome = {}
ns.Chrome = Chrome

Chrome.TAB_HEIGHT = 20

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

function Chrome.SetColor(textures, color)
	for _, t in ipairs(textures) do t:SetColorTexture(color[1], color[2], color[3], 1) end
end

local Tab = {}

-- Filter tab: "All 6". Box style (border gold when active) or underline style, by theme. Sizes
-- itself to its text. onHover (optional): called when the mouse enters.
function Chrome.Tab(parent, onClick, onHover, theme)
	local b = CreateFrame("Button", nil, parent)
	b.Bg = b:CreateTexture(nil, "BACKGROUND")
	b.Bg:SetAllPoints()
	b.Bg:SetColorTexture(1, 1, 1, 1)
	b.Edges = Chrome.Border(b, { 0, 0, 0, 0 })
	b.Line = b:CreateTexture(nil, "ARTWORK") -- underline style
	b.Line:SetPoint("BOTTOMLEFT", 4, 0)
	b.Line:SetPoint("BOTTOMRIGHT", -4, 0)
	b.Line:SetHeight(2)
	b.Label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.Count = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	b:SetScript("OnClick", function(self) onClick(self) end)
	b:SetScript("OnEnter", function(self)
		if self.onHover then self.onHover(self) end
		if not self.active then self:ShowState(true) end
	end)
	b:SetScript("OnLeave", function(self) self:ShowState(false) end)
	b.onHover = onHover
	b.Label:SetPoint("LEFT", 8, 0)
	b.Count:SetPoint("LEFT", b.Label, "RIGHT", 4, 0)
	for k, v in pairs(Tab) do b[k] = v end
	b:ApplyTheme(theme or ns.Theme.Get())
	return b
end

function Tab:ApplyTheme(theme)
	local t = theme.tab
	self.theme = t
	self.Bg:SetGradient("VERTICAL", CreateColor(t.bottom[1], t.bottom[2], t.bottom[3], t.bottom[4]),
		CreateColor(t.top[1], t.top[2], t.top[3], t.top[4]))
	self:ShowState(false)
end

-- Border, underline and text colour for the active / hovered / idle state.
function Tab:ShowState(hover)
	local t, active = self.theme, self.active
	Chrome.SetBorder(self.Edges, active and t.edgeOn or hover and t.edgeHover or t.edgeOff)
	local line = t.underline and (active and t.lineOn or hover and t.lineHover)
	self.Line:SetShown(line and true or false)
	if line then self.Line:SetColorTexture(line[1], line[2], line[3], 1) end
	local text = active and t.textOn or t.textOff
	self.Label:SetTextColor(text[1], text[2], text[3])
end

function Tab:Set(label, count, active)
	self.Label:SetText(label)
	self.Count:SetText(count and tostring(count) or "")
	self.active = active
	self:ShowState(false)
	local countWidth = count and (self.Count:GetUnboundedStringWidth() + 4) or 0
	self:SetSize(16 + self.Label:GetUnboundedStringWidth() + countWidth, Chrome.TAB_HEIGHT)
end
