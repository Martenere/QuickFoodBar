-- First-use window: shown at login while the list has no way to open (no key, no action bar macro),
-- unless the player ticked "Don't show this again". Two buttons do the setup; each shows when its
-- part is done, and the window stays open until Okay (or Escape), so the player can do both. Three
-- style buttons pick the list's look, shown in a preview with sample items under the window. A
-- checkbox turns the buff items (Options "buffItems") on or off; the preview has the Buffs tab while
-- it is ticked.
local _, ns = ...

local WelcomeBox = {}
ns.WelcomeBox = WelcomeBox

local WIDTH, HEIGHT = 340, 268
local DONE, NOT_DONE = { 0.3, 1, 0.3 }, { 0.6, 0.6, 0.6 }
local PREVIEW_GAP = 12
local PREVIEW_CATEGORY = { key = "food", label = "Food & Drink" }

-- A sample item per buff category (Categories key), for the preview.
WelcomeBox.BUFF_SAMPLES = {
	elixir = { itemID = 13452, name = "Elixir of the Mongoose", count = 3 },
	scroll = { itemID = 10307, name = "Scroll of Stamina IV", count = 5 },
	weapon = { itemID = 12404, name = "Dense Sharpening Stone", count = 8 },
	camp = { itemID = 279981, name = "Basic Campfire Kit", count = 1 },
}

-- The food samples, then the buff samples in category order while the buff items are on.
local function Samples(buffItems)
	local entries = ns.EditModeAnchor.Samples()
	for _, category in ipairs(buffItems and ns.Categories.list or {}) do
		local sample = category.buff and WelcomeBox.BUFF_SAMPLES[category.key]
		if sample then
			entries[#entries + 1] = { itemID = sample.itemID, name = sample.name, count = sample.count, quality = 1,
				icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(sample.itemID),
				kind = category.key, group = category.label, buff = true }
		end
	end
	return entries
end

-- actions: { SetKey(), PutOnActionBar(), Dismiss() (closed with the box ticked), Key() -> key or nil,
--   HasMacro() -> bool, Style() -> style, SetStyle(style), CanPreview() -> bool (false in combat),
--   BuffItems() -> bool, SetBuffItems(bool) (Options "buffItems") }
local function Create(actions)
	local f = CreateFrame("Frame", "QuickFoodBarWelcome", UIParent, "BasicFrameTemplateWithInset")
	f.actions = actions
	f:SetSize(WIDTH, HEIGHT)
	f:SetPoint("CENTER", 0, 160)
	f:SetFrameStrata("DIALOG")
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f.Title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.Title:SetPoint("TOP", 0, -5)
	f.Title:SetText(ns.TITLE)

	f.Text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.Text:SetPoint("TOP", 0, -36)
	f.Text:SetWidth(WIDTH - 40)
	f.Text:SetText(ns.TITLE .. " needs a way to open.\nSet a key, or put its button on an action bar.")

	local function Button(label, width, x, y, onClick)
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(width, 24)
		b:SetPoint("TOP", x, y)
		b:SetText(label)
		b:SetScript("OnClick", onClick)
		return b
	end
	local function Status(button)
		local s = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		s:SetPoint("TOP", button, "BOTTOM", 0, -3)
		return s
	end
	f.SetKey = Button("Set key", 140, -74, -78, function()
		-- Opening the Settings page closes every window Escape closes; keep this one out of that
		-- while the page is open, so Escape there closes only the page.
		WelcomeBox.SetEscapeCloses(false)
		actions.SetKey()
		if SettingsPanel and SettingsPanel:IsShown() then
			if not WelcomeBox.hookedSettings then
				WelcomeBox.hookedSettings = true
				SettingsPanel:HookScript("OnHide", function() WelcomeBox.SetEscapeCloses(true) end)
			end
		else
			WelcomeBox.SetEscapeCloses(true)
		end
	end)
	f.SetKey.Status = Status(f.SetKey)
	f.ActionBar = Button("Put on action bar", 140, 74, -78, function() actions.PutOnActionBar() end)
	f.ActionBar.Status = Status(f.ActionBar)

	f.StyleLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.StyleLabel:SetPoint("TOP", 0, -128)
	f.StyleLabel:SetText("Style")
	f.Styles = {}
	for i, style in ipairs(ns.SettingsPanel.STYLES) do
		local b = Button(style.label, 100, (i - 2) * 104, -146, function()
			actions.SetStyle(style.value)
			WelcomeBox.Refresh()
		end)
		b.value = style.value
		f.Styles[i] = b
	end

	local buff = ns.SettingsPanel.BUFF_ITEMS
	f.BuffItems = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	f.BuffItems:SetSize(24, 24)
	f.BuffItems:SetPoint("TOPLEFT", 14, -180)
	f.BuffItems:SetScript("OnClick", function(self)
		actions.SetBuffItems(self:GetChecked())
		WelcomeBox.Refresh()
	end)
	f.BuffItems.Label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.BuffItems.Label:SetPoint("TOPLEFT", f.BuffItems, "TOPRIGHT", 2, -5)
	f.BuffItems.Label:SetText(buff.label)
	f.BuffItems.Names = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.BuffItems.Names:SetPoint("TOPLEFT", f.BuffItems.Label, "BOTTOMLEFT", 0, -2)
	f.BuffItems.Names:SetText(buff.names .. ", when you carry them.")
	f.BuffItems.Names:SetWidth(WIDTH - 54)
	f.BuffItems.Names:SetJustifyH("LEFT")

	f.DontShow = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	f.DontShow:SetSize(24, 24)
	f.DontShow:SetPoint("BOTTOMLEFT", 14, 10)
	f.DontShow.Label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.DontShow.Label:SetPoint("LEFT", f.DontShow, "RIGHT", 2, 0)
	f.DontShow.Label:SetText("Don't show this again, even without a key")

	f.Okay = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.Okay:SetSize(80, 24)
	f.Okay:SetPoint("BOTTOMRIGHT", -12, 10)
	f.Okay:SetText("Okay")
	f.Okay:SetScript("OnClick", function() f:Hide() end)

	f:SetScript("OnHide", function(self)
		WelcomeBox.HidePreview()
		if self.DontShow:GetChecked() then actions.Dismiss() end
	end)
	return f
end

-- Whether Escape closes the window (it is in UISpecialFrames).
function WelcomeBox.SetEscapeCloses(on)
	local name = "QuickFoodBarWelcome"
	for i = #UISpecialFrames, 1, -1 do
		if UISpecialFrames[i] == name then table.remove(UISpecialFrames, i) end
	end
	if on then table.insert(UISpecialFrames, name) end
end

-- The list with sample items, under the window, in the chosen style. Not in combat (its rows are
-- secure buttons).
local function ShowPreview(f)
	if not f.actions.CanPreview() then return end
	local preview = WelcomeBox.preview
	if not preview then
		preview = ns.ListView.New(function() end, function() end, "QuickFoodBarWelcomePreview")
		WelcomeBox.preview = preview
	end
	preview:HideNow()
	preview:Render(Samples(f.actions.BuffItems()), PREVIEW_CATEGORY)
	preview:ShowPreview()
	preview.frame:ClearAllPoints()
	preview.frame:SetPoint("TOP", f, "BOTTOM", 0, -PREVIEW_GAP)
end

function WelcomeBox.HidePreview()
	local preview = WelcomeBox.preview
	if preview then
		preview:HideNow()
		preview.preview = false
	end
end

-- Show what is done (key, macro) and the chosen style.
function WelcomeBox.Refresh()
	local f = WelcomeBox.frame
	if not f or not f:IsShown() then return end
	local a = f.actions
	local key = a.Key()
	local function Mark(status, done, text)
		local c = done and DONE or NOT_DONE
		status:SetText(text)
		status:SetTextColor(c[1], c[2], c[3])
	end
	Mark(f.SetKey.Status, key ~= nil, key and ("Key: " .. key) or "No key yet")
	Mark(f.ActionBar.Status, a.HasMacro(), a.HasMacro() and "Button made" or "No button yet")
	local style = a.Style()
	for _, b in ipairs(f.Styles) do
		if b.value == style then b:LockHighlight() else b:UnlockHighlight() end
	end
	f.BuffItems:SetChecked(a.BuffItems())
	ShowPreview(f)
end

function WelcomeBox.Show(actions)
	WelcomeBox.frame = WelcomeBox.frame or Create(actions)
	WelcomeBox.SetEscapeCloses(true)
	WelcomeBox.frame.DontShow:SetChecked(false)
	WelcomeBox.frame:Show()
	WelcomeBox.Refresh()
end

function WelcomeBox.Hide()
	if WelcomeBox.frame then WelcomeBox.frame:Hide() end
end

function WelcomeBox.IsShown()
	return WelcomeBox.frame ~= nil and WelcomeBox.frame:IsShown()
end
