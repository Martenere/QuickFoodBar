-- Edit Mode preview of the list at its fixed position (Options "openAt" = "fixed"). While
-- Blizzard's Edit Mode is open, the list shows with fixed sample items under a blue Edit Mode box;
-- drag the box to move it. The move is saved in Options openX, openY (offset of the first row's
-- middle from the screen centre). Hidden when the list opens at the mouse.
--
-- Uses only EventRegistry's EditMode.Enter / EditMode.Exit callbacks: no Blizzard frame is changed,
-- so Edit Mode stays untainted.
local _, ns = ...

local EditModeAnchor = {}
ns.EditModeAnchor = EditModeAnchor

local FILL = { 0.0, 0.45, 0.9, 0.12 }
local EDGE = { 0.25, 0.65, 1, 0.9 }
local CATEGORY = { key = "food", label = "Food & Drink" }

-- Fixed sample items, strongest first: one of each look (bonus, health, mana). Details are what the
-- list shows for their Use texts on the Forever client (checked by edit_mode_samples_spec.lua).
EditModeAnchor.SAMPLES = {
	{ itemID = 12217, name = "Dragonbreath Chili", count = 4, detail = "Belch flame at enemies struck in melee (10 min)", kind = "food", bonus = true },
	{ itemID = 8766, name = "Morning Glory Dew", count = 10, detail = "3525 MP (118/s)", kind = "drink", resource = "mana" },
	{ itemID = 8952, name = "Roasted Quail", count = 20, detail = "2584 HP (86/s)", kind = "food", resource = "health" },
	{ itemID = 2680, name = "Spiced Wolf Meat", count = 3, detail = "72 HP (4/s) · +1 Agi · +5% XP", kind = "food", bonus = true },
	{ itemID = 159, name = "Refreshing Spring Water", count = 15, detail = "191 MP (11/s)", kind = "drink", resource = "mana" },
	{ itemID = 4540, name = "Tough Hunk of Bread", count = 9, detail = "72 HP (4/s)", kind = "food", resource = "health" },
}

-- The samples, with their icons (also the first-use window's style preview).
function EditModeAnchor.Samples()
	for _, entry in ipairs(EditModeAnchor.SAMPLES) do
		entry.quality = 1
		entry.icon = entry.icon or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.itemID))
	end
	return EditModeAnchor.SAMPLES
end

function EditModeAnchor.Create()
	local preview = ns.ListView.New(function() end, function() end, "QuickFoodBarPreview")

	local box = CreateFrame("Frame", "QuickFoodBarEditModeBox", UIParent)
	box:SetFrameStrata("FULLSCREEN") -- above the preview, so it takes the drag
	box:SetClampedToScreen(true)
	box:SetMovable(true)
	box:EnableMouse(true)
	box:RegisterForDrag("LeftButton")
	box:Hide()

	box.Bg = box:CreateTexture(nil, "BACKGROUND")
	box.Bg:SetAllPoints()
	box.Bg:SetColorTexture(FILL[1], FILL[2], FILL[3], FILL[4])
	ns.Chrome.Border(box, EDGE)
	box.Label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	box.Label:SetPoint("BOTTOM", box, "TOP", 0, 4)
	box.Label:SetText(ns.TITLE)

	box:SetScript("OnDragStart", function(self) self:StartMoving() end)
	box:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		EditModeAnchor.Save(self)
	end)
	EditModeAnchor.box, EditModeAnchor.preview = box, preview
	return box, preview
end

-- Show the preview at the saved position, with the box over it; the preview follows the box.
function EditModeAnchor.Show()
	local box, preview = EditModeAnchor.box, EditModeAnchor.preview
	preview:Render(EditModeAnchor.Samples(), CATEGORY)
	local left, top = preview:ShowPreview()
	local frame = preview.frame
	local w, h = frame:GetWidth(), frame:GetHeight()
	box.start = { left + w / 2, top - h / 2 }
	box:SetSize(w, h)
	box:ClearAllPoints()
	box:SetPoint("CENTER", UIParent, "BOTTOMLEFT", box.start[1], box.start[2])
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", box, "CENTER")
	box:Show()
end

function EditModeAnchor.Hide()
	if not EditModeAnchor.box then return end
	EditModeAnchor.box:Hide()
	EditModeAnchor.preview:HideNow()
	EditModeAnchor.preview.preview = false
end

-- Save how far the box moved since it was shown.
function EditModeAnchor.Save(box)
	local x, y = box:GetCenter()
	local db = ns.Options.db
	db.openX = math.floor(db.openX + x - box.start[1] + 0.5)
	db.openY = math.floor(db.openY + y - box.start[2] + 0.5)
	box.start = { x, y }
end

-- The preview and its box are made the first time Edit Mode opens with the list at a fixed
-- position: most players keep "at the mouse" and never need a second list.
function EditModeAnchor.Register()
	if not (EventRegistry and EventRegistry.RegisterCallback) then return end
	EventRegistry:RegisterCallback("EditMode.Enter", function()
		if ns.Options.Get("openAt") ~= "fixed" then return end
		if not EditModeAnchor.box then EditModeAnchor.Create() end
		EditModeAnchor.Show()
	end, EditModeAnchor)
	EventRegistry:RegisterCallback("EditMode.Exit", function() EditModeAnchor.Hide() end, EditModeAnchor)
end
