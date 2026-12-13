local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

-- Hypermodern hover: the lit layer sweeps in over a short time, then stays until the row is left.
local ENTRY = { itemID = 7, name = "Roasted Quail", icon = 1, count = 1, quality = 1, detail = "2584 HP", kind = "food" }

describe("hypermodern hover sweep", function()
	local ns, skin, row

	before_each(function()
		FakeUI.Install({ time = 0 })
		ns = Addon.Load({ "core/Options.lua", "core/Tween.lua", "ui/Chrome.lua", "ui/RowButton.lua",
			"ui/skins/Skins.lua", "ui/skins/Hypermodern.lua" })
		ns.Player = { FullColor = function(_, normal) return normal end }
		skin = ns.Skins.Get("hypermodern")
		row = skin.NewRow(CreateFrame("Frame", nil, UIParent), "TestSweepRow",
			{ OnClick = function() end, OnEnter = function() end, OnLeave = function() end })
		row:SetEntry(ENTRY, "1")
		row:Fit(skin.metrics.rowWidth)
	end)

	after_each(function() FakeUI.Uninstall() end)

	local function Lit()
		for _, t in ipairs(row.Lit) do if not t:IsShown() then return false end end
		return true
	end

	local function Run(seconds)
		for _ = 1, seconds * 60 do
			FakeUI.SetTime(GetTime() + 1 / 60)
			local step = row:GetScript("OnUpdate")
			if step then step(row, 1 / 60) end
		end
	end

	it("lights the row after the sweep, stops animating and unlights it on leave", function()
		assert.is_false(Lit())
		row:SetSelected(true)
		Run(1)
		assert.is_nil(row:GetScript("OnUpdate"))
		assert.is_true(Lit())
		row:SetSelected(false)
		assert.is_false(Lit())
	end)

	it("stays unlit when left during the sweep", function()
		row:SetSelected(true)
		Run(0.05)
		row:SetSelected(false)
		Run(1)
		assert.is_false(Lit())
		assert.is_false(row.Glow:IsShown())
	end)

	it("draws the hover bar, hotkey and active tab in the chosen accent", function()
		for name, color in pairs(ns.Options.ACCENTS) do
			ns.Options.Init({ accentColor = name })
			row:SetSelected(true)
			for _, t in ipairs(row.Accent) do assert.same(color, { unpack(t.vertexColor, 1, 3) }) end
			assert.same(color, row.Key.textColor)
			local tab = skin.NewTab(UIParent, function() end)
			tab:Set("Food", 2, true)
			assert.same(color, { tab.Bg[1].gradient[2]:GetRGB() })
			row:SetSelected(false)
		end
	end)
end)
