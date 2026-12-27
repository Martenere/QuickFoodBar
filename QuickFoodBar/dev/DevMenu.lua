-- Development commands in one small window: the "Development commands" key binding (Options >
-- Keybindings) or /qfb dev opens it, then a click or key 1-9 runs a command. Each button is a secure
-- macro button, so a click runs its line as if typed: the client blocks ReloadUI from addon code.
-- Add a command to DevMenu.COMMANDS: its place in the list is its key.
local _, ns = ...

local DevMenu = {}
ns.DevMenu = DevMenu

BINDING_NAME_QUICKFOODBAR_DEV = "Development commands"

-- { label, macro (the line to run) }.
DevMenu.COMMANDS = {
	{ label = "Self-test", macro = "/qfb selftest" },
	{ label = "Self-test in each UI suite", macro = "/qfb selftest suites" },
	{ label = "Self-test with screenshots", macro = "/qfb selftest shots" },
	{ label = "Stop the suite run, restore addons", macro = "/qfb selftest suites restore" },
	{ label = "Toggle the list (action bar macro)", macro = "/qfb toggle" },
	{ label = "Export tooltip texts", macro = "/qfb export" },
	{ label = "Harvest effect texts", macro = "/qfb harvest" },
	{ label = "Reload", macro = "/reload" },
	{ label = "Screenshots for the addon page", macro = "/qfb shots" },
}

local WIDTH, ROW, MAX_KEYS = 300, 26, 9

local function BindKeys(f)
	for i = 1, math.min(#DevMenu.COMMANDS, MAX_KEYS) do
		SetOverrideBindingClick(f, true, tostring(i), f.buttons[i]:GetName(), "LeftButton")
	end
end

local function Create()
	local f = CreateFrame("Frame", "QuickFoodBarDev", UIParent, "BasicFrameTemplateWithInset")
	f:SetWidth(WIDTH)
	f:SetFrameStrata("DIALOG")
	f:SetPoint("CENTER")
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f.Title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.Title:SetPoint("TOP", 0, -5)
	f.Title:SetText(ns.TITLE .. ": development")
	f.buttons = {}
	for i, entry in ipairs(DevMenu.COMMANDS) do
		local b = CreateFrame("Button", "QuickFoodBarDevButton" .. i, f, "SecureActionButtonTemplate,UIPanelButtonTemplate")
		b:SetSize(WIDTH - 24, ROW - 4)
		b:SetPoint("TOPLEFT", 12, -30 - (i - 1) * ROW)
		b:SetText((i <= MAX_KEYS and i .. "   " or "") .. entry.label)
		b:RegisterForClicks("LeftButtonUp")
		b:SetAttribute("useOnKeyDown", false)
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", entry.macro)
		b:SetScript("PostClick", function() f:Hide() end)
		f.buttons[i] = b
	end
	f:SetHeight(40 + #DevMenu.COMMANDS * ROW)
	f:SetScript("OnShow", BindKeys)
	f:SetScript("OnHide", ClearOverrideBindings)
	-- Fires just before combat lockdown, while the window and its key bindings can still change.
	f:RegisterEvent("PLAYER_REGEN_DISABLED")
	f:SetScript("OnEvent", f.Hide)
	table.insert(UISpecialFrames, f:GetName()) -- Escape closes it
	f:Hide()
	return f
end

-- Secure buttons cannot be made or shown in combat.
function DevMenu.Toggle()
	if InCombatLockdown() then return print(ns.TITLE .. ": the development window opens out of combat.") end
	DevMenu.frame = DevMenu.frame or Create()
	if DevMenu.frame:IsShown() then DevMenu.frame:Hide() else DevMenu.frame:Show() end
end

function QuickFoodBar_OnDevBinding()
	DevMenu.Toggle()
end
