local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")
local Food = require("tests.helpers.food")

-- The hover sweep runs every frame for a moment: it must not make new objects each frame.
describe("hypermodern hover sweep cost", function()
	after_each(function() FakeUI.Uninstall() end)

	it("makes no colours while it sweeps, and still fades the glow out", function()
		FakeUI.Install({ time = 0 })
		local ns = Addon.Load(Addon.WithEffects({ "Options", "Tween", "Chrome", "RowButton", "Skins", "Hypermodern" }))
		ns.Player = { FullColor = function(_, normal) return normal end }
		local ENTRY = Food.Entry(ns, { itemID = 7, name = "Roasted Quail", count = 1, quality = 1 },
			{ restores = { Food.Health(2584) } })
		local skin = ns.Skins.Get("hypermodern")
		local row = skin.NewRow(CreateFrame("Frame", nil, UIParent), "TestCostRow",
			{ OnClick = function() end, OnEnter = function() end, OnLeave = function() end })
		row:SetEntry(ENTRY, "1")
		row:Fit(skin.metrics.rowWidth)
		row:SetSelected(true)

		local made, realCreate = 0, CreateColor
		CreateColor = function(...)
			made = made + 1
			return realCreate(...)
		end
		local alphas = {}
		while row:GetScript("OnUpdate") do
			FakeUI.SetTime(GetTime() + 1 / 60)
			row:GetScript("OnUpdate")(row, 1 / 60)
			local g = row.Glow.gradient
			if row.Glow:IsShown() and g then alphas[#alphas + 1] = g[3].a end
		end
		CreateColor = realCreate

		assert.equals(0, made)
		assert.truthy(#alphas > 1, "the glow never showed")
		assert.truthy(alphas[#alphas] < alphas[1], "the glow does not fade")
	end)
end)
