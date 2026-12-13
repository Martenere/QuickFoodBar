local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

-- Blizzlike variants being tried out: every variant the option allows draws a working Blizzlike skin
-- with the same sizes, and only the Blizzlike style uses it.
local ENTRY = { itemID = 7, name = "Roasted Quail", icon = 1, count = 20, quality = 1, detail = "2584 HP (86/s)",
	resource = "health", kind = "food" }

describe("Blizzlike variants", function()
	local ns, options

	before_each(function()
		FakeUI.Install()
		ns = Addon.Load({ "core/Options.lua", "ui/Chrome.lua", "ui/RowButton.lua", "ui/skins/Skins.lua",
			"ui/skins/Neutral.lua", "ui/skins/Blizzlike.lua", "ui/skins/Hypermodern.lua" })
		ns.Player = { FullColor = function(_, normal) return normal end }
		options = ns.Options.Init({})
	end)

	after_each(function() FakeUI.Uninstall() end)

	it("draws Blizzlike unchanged by default", function()
		assert.equals("blizzlike", ns.Skins.ForStyle("blizzlike").key)
	end)

	it("leaves the other styles alone", function()
		for variant in pairs(ns.Options.CHOICES.blizzlikeVariant) do
			options.blizzlikeVariant = variant
			for _, style in ipairs(ns.Skins.ORDER) do
				if style ~= "blizzlike" then assert.equals(style, ns.Skins.ForStyle(style).key) end
			end
		end
	end)

	local Options = Addon.Load({ "core/Options.lua" }).Options
	for variant in pairs(Options.CHOICES.blizzlikeVariant) do
		it(variant .. " makes rows, tabs and a panel with the Blizzlike sizes", function()
			options.blizzlikeVariant = variant
			local skin = ns.Skins.ForStyle("blizzlike")
			assert.truthy(skin.key:find("^blizzlike"))
			assert.same(ns.Skins.Get("blizzlike").metrics, skin.metrics)
			local parent = CreateFrame("Frame", nil, UIParent)

			local row = skin.NewRow(parent, "TestVariant" .. variant .. "Row",
				{ OnClick = function() end, OnEnter = function() end, OnLeave = function() end })
			row:SetEntry(ENTRY, "1")
			assert.equals(ENTRY.name, row.Name:GetText())
			assert.truthy(row:Fit(skin.metrics.rowWidth) > 0)
			local idle = row.Name.textColor
			row:SetSelected(true)
			row:SetSelected(false)
			assert.same(idle, row.Name.textColor)

			local tab = skin.NewTab(parent, function() end, function() end)
			tab:Set("Food", 4, true)
			assert.truthy(tab:GetWidth() > 0)

			local panel = skin.NewPanel(parent)
			panel:SetTitle("Food & Drink")
			assert.equals("Food & Drink", panel.Title:GetText())
		end)
	end
end)
