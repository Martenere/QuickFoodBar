-- A small window with the quick overview of how the list works. Opened from the settings ("Quick
-- overview" button) or with /cw help; sits beside the settings window when it is open. Escape closes
-- it.
local addonName, ns = ...

local HelpBox = {}
ns.HelpBox = HelpBox

local WIDTH = 320

local function Create()
	local f = CreateFrame("Frame", "ConsumableWheelHelp", UIParent, "BasicFrameTemplateWithInset")
	f:SetWidth(WIDTH)
	f:SetFrameStrata("DIALOG")
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f.Title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.Title:SetPoint("TOP", 0, -5)
	f.Title:SetText(addonName .. ": quick overview")
	f.Text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.Text:SetPoint("TOPLEFT", 16, -34)
	f.Text:SetWidth(WIDTH - 32)
	f.Text:SetJustifyH("LEFT")
	f.Text:SetWordWrap(true)
	table.insert(UISpecialFrames, f:GetName()) -- Escape closes it
	return f
end

-- lines: list of strings, shown as bullet points.
function HelpBox.Show(lines)
	HelpBox.frame = HelpBox.frame or Create()
	local f = HelpBox.frame
	local text = {}
	for i, line in ipairs(lines) do text[i] = "• " .. line end
	f.Text:SetText(table.concat(text, "\n\n"))
	f:SetHeight(f.Text:GetStringHeight() + 52)
	f:ClearAllPoints()
	if SettingsPanel and SettingsPanel:IsShown() then
		f:SetPoint("TOPLEFT", SettingsPanel, "TOPRIGHT", 4, 0)
	else
		f:SetPoint("CENTER")
	end
	f:Show()
end

function HelpBox.Toggle(lines)
	if HelpBox.frame and HelpBox.frame:IsShown() then HelpBox.frame:Hide() else HelpBox.Show(lines) end
end
