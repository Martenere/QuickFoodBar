-- Small non-secure parts around the rows: 1 px borders, rounded rects and filter tabs. Dark warm
-- brown with Blizzard gold.
local _, ns = ...

local Chrome = {}
ns.Chrome = Chrome

local GOLD = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
local TAN = { 0.78, 0.70, 0.48 }
local EDGE_ON = { 0.79, 0.64, 0.15, 1 }
local EDGE_OFF = { 0.29, 0.23, 0.12, 1 }
local EDGE_HOVER = { 0.48, 0.38, 0.19, 1 }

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
function Chrome.RoundRect(frame, radius, inset, sublevel, color)
	local function Rect(x, y)
		local t = frame:CreateTexture(nil, "BACKGROUND", nil, sublevel)
		t:SetPoint("TOPLEFT", x, -y)
		t:SetPoint("BOTTOMRIGHT", -x, y)
		return t
	end
	local rects = { Rect(inset, inset + radius), Rect(inset + radius, inset) }
	if radius >= 2 then rects[3] = Rect(inset + 1, inset + 1) end
	Chrome.SetColor(rects, color)
	return rects
end

function Chrome.SetColor(textures, color)
	for _, t in ipairs(textures) do t:SetColorTexture(color[1], color[2], color[3], 1) end
end

local function Backdrop(frame, bottom, top)
	frame.Bg = frame:CreateTexture(nil, "BACKGROUND")
	frame.Bg:SetAllPoints()
	frame.Bg:SetColorTexture(1, 1, 1, 1)
	frame.Bg:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], 0.92), CreateColor(top[1], top[2], top[3], 0.92))
end

-- Filter tab: "All 6", gold border when active. Sizes itself to its text. onHover (optional): called
-- when the mouse enters.
function Chrome.Tab(parent, onClick, onHover)
	local b = CreateFrame("Button", nil, parent)
	Backdrop(b, { 0.06, 0.045, 0.03 }, { 0.17, 0.13, 0.08 })
	b.Edges = Chrome.Border(b, EDGE_OFF)
	b.Label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.Count = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	b:SetScript("OnClick", function(self) onClick(self) end)
	b:SetScript("OnEnter", function(self)
		if self.onHover then self.onHover(self) end
		if not self.active then Chrome.SetBorder(self.Edges, EDGE_HOVER) end
	end)
	b:SetScript("OnLeave", function(self) Chrome.SetBorder(self.Edges, self.active and EDGE_ON or EDGE_OFF) end)
	b.onHover = onHover

	b.Label:SetPoint("LEFT", 8, 0)
	b.Count:SetPoint("LEFT", b.Label, "RIGHT", 4, 0)
	function b:Set(label, count, active)
		self.Label:SetText(label)
		self.Count:SetText(count and tostring(count) or "")
		self.active = active
		Chrome.SetBorder(self.Edges, active and EDGE_ON or EDGE_OFF)
		if active then self.Label:SetTextColor(GOLD.r, GOLD.g, GOLD.b) else self.Label:SetTextColor(TAN[1], TAN[2], TAN[3]) end
		local countWidth = count and (self.Count:GetUnboundedStringWidth() + 4) or 0
		self:SetSize(16 + self.Label:GetUnboundedStringWidth() + countWidth, Chrome.TAB_HEIGHT)
	end
	return b
end
