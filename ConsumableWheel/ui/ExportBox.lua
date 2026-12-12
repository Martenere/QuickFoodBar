-- A window with selectable text, for copying data out of the game: Ctrl+A, Ctrl+C. Escape closes it.
local addonName, ns = ...

local ExportBox = {}
ns.ExportBox = ExportBox

local function Create()
	local f = CreateFrame("Frame", "ConsumableWheelExport", UIParent, "BasicFrameTemplateWithInset")
	f:SetSize(640, 420)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f.Title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.Title:SetPoint("TOP", 0, -5)
	f.Title:SetText(addonName .. " export: Ctrl+A, then Ctrl+C")

	local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 12, -30)
	scroll:SetPoint("BOTTOMRIGHT", -32, 12)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject(ChatFontNormal)
	edit:SetWidth(580)
	edit:SetScript("OnEscapePressed", function() f:Hide() end)
	scroll:SetScrollChild(edit)
	f.Edit = edit
	table.insert(UISpecialFrames, f:GetName()) -- Escape closes it
	return f
end

function ExportBox.Show(text)
	ExportBox.frame = ExportBox.frame or Create()
	local f = ExportBox.frame
	f.Edit:SetText(text)
	f:Show()
	f.Edit:SetFocus()
	f.Edit:HighlightText()
end
