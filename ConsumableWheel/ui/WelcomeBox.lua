-- First-use window: shown at login while the list has no way to open (no key, no action bar macro),
-- unless the player ticked "Don't show this again". Two buttons do the setup.
local addonName, ns = ...

local WelcomeBox = {}
ns.WelcomeBox = WelcomeBox

local WIDTH, HEIGHT = 340, 150

-- actions: { SetKey(), PutOnActionBar(), Dismiss() } (Dismiss: the box was closed with the box ticked)
local function Create(actions)
	local f = CreateFrame("Frame", "ConsumableWheelWelcome", UIParent, "BasicFrameTemplateWithInset")
	f:SetSize(WIDTH, HEIGHT)
	f:SetPoint("CENTER", 0, 120)
	f:SetFrameStrata("DIALOG")
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f.Title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.Title:SetPoint("TOP", 0, -5)
	f.Title:SetText(addonName)

	f.Text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.Text:SetPoint("TOP", 0, -36)
	f.Text:SetWidth(WIDTH - 40)
	f.Text:SetText(addonName .. " needs a way to open.\nSet a key, or put its button on an action bar.")

	local function Button(label, x, onClick)
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(140, 24)
		b:SetPoint("TOP", x, -78)
		b:SetText(label)
		b:SetScript("OnClick", onClick)
		return b
	end
	f.SetKey = Button("Set key", -74, function() actions.SetKey() end)
	f.ActionBar = Button("Put on action bar", 74, function() actions.PutOnActionBar() end)

	f.DontShow = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	f.DontShow:SetSize(24, 24)
	f.DontShow:SetPoint("BOTTOMLEFT", 14, 10)
	f.DontShow.Label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.DontShow.Label:SetPoint("LEFT", f.DontShow, "RIGHT", 2, 0)
	f.DontShow.Label:SetText("Don't show this again, even without a key")

	f:SetScript("OnHide", function(self)
		if self.DontShow:GetChecked() then actions.Dismiss() end
	end)
	table.insert(UISpecialFrames, f:GetName()) -- Escape closes it
	return f
end

function WelcomeBox.Show(actions)
	WelcomeBox.frame = WelcomeBox.frame or Create(actions)
	WelcomeBox.frame.DontShow:SetChecked(false)
	WelcomeBox.frame:Show()
end

function WelcomeBox.Hide()
	if WelcomeBox.frame then WelcomeBox.frame:Hide() end
end

function WelcomeBox.IsShown()
	return WelcomeBox.frame ~= nil and WelcomeBox.frame:IsShown()
end
