-- Edit Mode box for the list's fixed position (Options "openAt" = "fixed"). While Blizzard's Edit
-- Mode is open, a blue box like Blizzard's own shows where the list opens; drag it to move it. The
-- box centre is saved as Options openX, openY: the offset from the screen centre.
--
-- Uses only EventRegistry's EditMode.Enter / EditMode.Exit callbacks: no Blizzard frame is changed,
-- so Edit Mode stays untainted.
local addonName, ns = ...

local EditModeAnchor = {}
ns.EditModeAnchor = EditModeAnchor

EditModeAnchor.WIDTH, EditModeAnchor.HEIGHT = 272, 64
local FILL = { 0.0, 0.45, 0.9, 0.3 }
local EDGE = { 0.25, 0.65, 1, 0.9 }

function EditModeAnchor.Create()
	local box = CreateFrame("Frame", "ConsumableWheelEditModeBox", UIParent)
	box:SetSize(EditModeAnchor.WIDTH, EditModeAnchor.HEIGHT)
	box:SetFrameStrata("DIALOG")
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
	box.Label:SetPoint("CENTER")
	box.Label:SetText(addonName)

	box:SetScript("OnDragStart", function(self) self:StartMoving() end)
	box:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		EditModeAnchor.Save(self)
	end)
	EditModeAnchor.box = box
	return box
end

-- Put the box at the saved position.
function EditModeAnchor.Place(box)
	box:ClearAllPoints()
	box:SetPoint("CENTER", UIParent, "CENTER", ns.Options.Get("openX"), ns.Options.Get("openY"))
end

function EditModeAnchor.Save(box)
	local x, y = box:GetCenter()
	local cx, cy = UIParent:GetCenter()
	ns.Options.db.openX = math.floor(x - cx + 0.5)
	ns.Options.db.openY = math.floor(y - cy + 0.5)
	EditModeAnchor.Place(box) -- anchored to the centre again, so it keeps its place on resize
end

-- Show the box in Edit Mode, only when the list opens at a fixed position.
function EditModeAnchor.Register()
	if not (EventRegistry and EventRegistry.RegisterCallback) then return end
	local box = EditModeAnchor.box or EditModeAnchor.Create()
	EventRegistry:RegisterCallback("EditMode.Enter", function()
		if ns.Options.Get("openAt") ~= "fixed" then return end
		EditModeAnchor.Place(box)
		box:Show()
	end, EditModeAnchor)
	EventRegistry:RegisterCallback("EditMode.Exit", function() box:Hide() end, EditModeAnchor)
end
