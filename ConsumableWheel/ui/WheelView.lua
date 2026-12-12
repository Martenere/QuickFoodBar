-- Radial frame that shows wheel entries around the cursor. Display only: no actions yet.
local _, ns = ...

local WheelView = {}
ns.WheelView = WheelView

local BUTTON_SIZE, GAP, MIN_RADIUS = 40, 10, 70

local View = {}
View.__index = View

local function CreateButton(parent)
	local button = CreateFrame("Frame", nil, parent)
	button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
	button:EnableMouse(true)

	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints()

	button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	button.count:SetPoint("BOTTOMRIGHT", -2, 2)

	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(self.itemID)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return button
end

function WheelView.New()
	local frame = CreateFrame("Frame", "ConsumableWheelFrame", UIParent)
	frame:SetSize(1, 1)
	frame:SetFrameStrata("DIALOG")
	frame:Hide()

	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("CENTER")

	return setmetatable({ frame = frame, title = title, buttons = {} }, View)
end

function View:Render(entries, category)
	self.title:SetText(#entries > 0 and category.label or "No " .. category.label)

	local radius = ns.Wheel.Radius(#entries, BUTTON_SIZE, GAP, MIN_RADIUS)
	local positions = ns.Wheel.Layout(#entries, radius)
	for i, entry in ipairs(entries) do
		local button = self.buttons[i] or CreateButton(self.frame)
		self.buttons[i] = button
		button.itemID = entry.itemID
		button.icon:SetTexture(entry.icon)
		button.count:SetText(entry.count > 1 and entry.count or "")
		button:ClearAllPoints()
		button:SetPoint("CENTER", self.frame, "CENTER", positions[i].x, positions[i].y)
		button:Show()
	end
	for i = #entries + 1, #self.buttons do
		self.buttons[i]:Hide()
	end
end

-- Center the wheel on the cursor.
function View:Show()
	local scale = UIParent:GetEffectiveScale()
	local x, y = GetCursorPosition()
	self.frame:ClearAllPoints()
	self.frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	self.frame:Show()
end

function View:Hide()
	local owner = GameTooltip:GetOwner()
	if owner and owner:GetParent() == self.frame then GameTooltip:Hide() end
	self.frame:Hide()
end

function View:IsShown()
	return self.frame:IsShown()
end
