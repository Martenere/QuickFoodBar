-- "/qfb shots", for development: the screenshots scripts/shots.sh builds the addon page pictures
-- from. First the world with the UI hidden, as their background. Then, per style in Skins.ORDER, the
-- list on the tab it opens on and on the Buffs tab, each over a black and then a white screen: the two
-- differ only where the list lets the screen through, which gives the list with its transparency.
-- The list shows the bags (they must hold buff items), in the middle of the screen, the first row lit
-- and without its tooltip. Screenshots are PNG during the run: JPEG blurs the difference.
local _, ns = ...

local Shots = {}
ns.Shots = Shots

Shots.SETTLE = 0.3 -- seconds from a change on screen to its screenshot
Shots.WAIT = 1.2 -- seconds from a screenshot to the next change: the client names the files by the second
Shots.SHADES = { 0, 1 } -- black, white
Shots.AGAIN, Shots.TRIES = 0.5, 10 -- how long a list may wait for its items' texts

local function Say(text)
	print(ns.TITLE .. ": " .. text)
end

-- Run the steps (functions) one after another, each `after` seconds after the one before it. A step
-- that returns false or fails ends the run; one that returns "again" runs again after Shots.AGAIN
-- seconds. `finally` runs once in every case.
local function Run(steps, finally)
	local i = 0
	local function Next(again)
		if not again then i = i + 1 end
		local step = steps[i]
		if not step then return finally() end
		C_Timer.After(again and Shots.AGAIN or step.after, function()
			local ok, result = pcall(step.run)
			if ok and result == "again" then return Next(true) end
			if not ok or result == false then
				if not ok then Say("screenshots stopped: " .. tostring(result)) end
				return finally()
			end
			Next()
		end)
	end
	Next()
end

-- The first row lit, no tooltip, and nothing that follows the real mouse. A refresh of the open list
-- hands the rows back to the mouse, so this runs before every screenshot. The client's "Screen
-- Captured" line of the screenshot before would show above the list.
local function Pose(view)
	if ActionStatus then ActionStatus:Hide() end
	view:SetClickable(false)
	view:Select(view.used > 0 and view.rows[1] or nil)
	view:ShowTooltip(nil)
end

function Shots.Start()
	if Shots.running then return end
	if ns.Player.InCombat() then return Say("no screenshots in combat.") end
	local db, view = ns.Options.db, ns.App.view
	local keys, before = { "style", "instant", "openAt", "openX", "openY" }, {}
	for _, key in ipairs(keys) do before[key] = db[key] end
	local format = GetCVar("screenshotFormat")
	local backdrop = Shots.backdrop or view.frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	Shots.backdrop = backdrop
	backdrop:SetAllPoints(UIParent)
	backdrop:Hide()
	Shots.running = true
	SetCVar("screenshotFormat", "png")
	db.instant, db.openAt, db.openX, db.openY = true, "fixed", 0, 0

	local taken = 0
	local function Shoot()
		Screenshot()
		taken = taken + 1
	end
	local steps = {
		-- Opening the list asks the client for its items' texts, which after a reload takes a moment.
		{ after = 0, run = function() ns.App.Open() view:HideNow() UIParent:SetAlpha(0) end },
		{ after = Shots.SETTLE, run = Shoot },
		{ after = Shots.WAIT, run = function() UIParent:SetAlpha(1) end },
	}
	local buffs = ns.Groups.BUFFS.key
	for _, style in ipairs(ns.Skins.ORDER) do
		for _, tab in ipairs({ false, buffs }) do
			local opened = 0
			steps[#steps + 1] = { after = 0, run = function()
				opened = opened + 1
				view:HideNow()
				db.style = style
				ns.App.Open()
				-- Item texts still loading: open it anew, until the tries run out (an item may have none).
				if ns.App.waiting and opened < Shots.TRIES then return "again" end
				if tab then view:SetTab(tab) end
				if tab and view.tab ~= tab then
					Say("no buff items in the bags: no Buffs tab to show.")
					return false
				end
			end }
			for _, shade in ipairs(Shots.SHADES) do
				steps[#steps + 1] = { after = 0, run = function()
					if not view:IsShown() then
						Say("the list closed (combat?): screenshots stopped.")
						return false
					end
					backdrop:SetColorTexture(shade, shade, shade, 1)
					backdrop:Show()
					Pose(view)
				end }
				steps[#steps + 1] = { after = Shots.SETTLE, run = function()
					Pose(view)
					Shoot()
				end }
				steps[#steps + 1] = { after = Shots.WAIT, run = function() end }
			end
		end
	end
	local wanted = 1 + #ns.Skins.ORDER * 2 * #Shots.SHADES
	Run(steps, function()
		UIParent:SetAlpha(1)
		backdrop:Hide()
		view:HideNow()
		for _, key in ipairs(keys) do db[key] = before[key] end
		SetCVar("screenshotFormat", format)
		Shots.running = false
		if taken == wanted then
			Say(taken .. " screenshots taken. Now run scripts/shots.sh.")
		else
			Say("only " .. taken .. " of " .. wanted .. " screenshots taken: run /qfb shots again.")
		end
	end)
end
