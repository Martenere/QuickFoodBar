local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

-- A refresh while the list is open (item data or the bags changed) must not change what is lit, as
-- that is what a click uses.
local FOOD = { key = "food", label = "Food & Drink" }

local function Entry(itemID, name, kind)
	return { itemID = itemID, count = 1, name = name, icon = 1, kind = kind, detail = "x" }
end

local ENTRIES = { Entry(1, "Dumplings", "food"), Entry(2, "Dew", "drink"), Entry(3, "Quail", "food") }

describe("ListView refresh", function()
	local ns, view

	before_each(function()
		FakeUI.Install({ cursor = { 500, 600 } })
		ns = Addon.Load({ "Options", "Groups", "ListLayout", "Tween",
			"Chrome", "RowButton", "Skins", "Neutral", "Blizzlike", "Hypermodern", "ListView" })
		ns.Player = { FullColor = function(_, normal) return normal end }
		ns.Options.Init({})
		view = ns.ListView.New(function() end, function() end)
		view:Render(ENTRIES, FOOD)
	end)

	after_each(function() FakeUI.Uninstall() end)

	local function Lit() return view.selected and view.selected.entry.itemID end

	it("keeps the hovered row lit, in every style", function()
		for _, style in ipairs(ns.Skins.ORDER) do
			ns.Options.db.style = style
			view:Show()
			local row = view.rows[3]
			FakeUI.Run(row, "OnEnter")
			view:Render(ENTRIES, FOOD)
			assert.is_true(view.selected == row, style)
			assert.equals(3, Lit(), style)
			view:HideNow()
		end
	end)

	it("in slide mode keeps the lit item and what a click uses, also when it moved", function()
		ns.Options.db.selectMode = "slide"
		ns.Options.db.slideStep = 20
		view:Show()
		FakeUI.cursor = { 500, 600 - 40 } -- two steps down: the third row
		FakeUI.Update()
		assert.equals(3, Lit())
		view:Render({ ENTRIES[1], ENTRIES[3], ENTRIES[2] }, FOOD) -- Quail moved up one row
		FakeUI.Update()
		assert.equals(3, Lit())
		assert.equals("item:3", view.pick:GetAttribute("item"))
		FakeUI.cursor = { 500, 600 - 60 } -- one more step down from there: the next row
		FakeUI.Update()
		assert.equals(2, Lit())
	end)

	it("lights nothing when the lit row is gone after the refresh", function()
		view:Show()
		FakeUI.Run(view.rows[3], "OnEnter")
		view:Render({ ENTRIES[1] }, FOOD)
		assert.is_nil(view.selected)
	end)

	it("opens again with nothing lit, and slide mode on the first row", function()
		view:Show()
		FakeUI.Run(view.rows[2], "OnEnter")
		view:HideNow()
		view:Show()
		assert.is_nil(view.selected)
		view:HideNow()
		ns.Options.db.selectMode = "slide"
		view:Show()
		assert.equals(1, Lit())
	end)
end)
