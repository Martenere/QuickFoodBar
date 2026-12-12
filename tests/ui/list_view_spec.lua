local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

local FOOD = { key = "food", label = "Food & Drink" }

local function Entry(itemID, name, detail)
	return { itemID = itemID, count = 1, name = name, icon = 1, detail = detail }
end

describe("ListView", function()
	local ns, view, used

	before_each(function()
		FakeUI.Install({ cursor = { 500, 600 } })
		ns = Addon.Load({ "core/Options.lua", "core/ListLayout.lua", "core/Tween.lua", "ui/ListRow.lua", "ui/ListView.lua" })
		ns.Player = { FullColor = function(_, normal) return normal end }
		used = 0
		view = ns.ListView.New(function() used = used + 1 end)
		view:Render({ Entry(11, "Water", "437 MP (21/s)"), Entry(12, "Bread", "61 HP (3/s)") }, FOOD)
	end)

	after_each(function() FakeUI.Uninstall() end)

	it("makes each row a secure button that uses its item on left-button release", function()
		local row = view.rows[1]
		assert.equals("SecureActionButtonTemplate", row.template)
		assert.equals("item", row:GetAttribute("type1"))
		assert.equals("item:11", row:GetAttribute("item"))
		assert.is_false(row:GetAttribute("useOnKeyDown"))
		assert.same({ "LeftButtonUp" }, row.clicks)
		assert.equals("item:12", view.rows[2]:GetAttribute("item"))
	end)

	it("hides rows it no longer needs", function()
		view:Render({ Entry(11, "Water", "x") }, FOOD)
		assert.is_true(view.rows[1]:IsOwnShown())
		assert.is_false(view.rows[2]:IsOwnShown())
	end)

	it("opens with the middle of the first row under the cursor", function()
		view:Show()
		local p = view.frame.points[1]
		assert.equals(UIParent, p.relativeTo)
		local firstRowMiddle = p.y - 18 - view.heights[1] / 2 -- header line, then half the row
		assert.equals(600, firstRowMiddle)
		assert.equals(500, p.x + 15) -- cursor over the icon
	end)

	it("lets the gap below a row belong to the row", function()
		assert.same({ 0, 0, 0, -2 }, view.rows[1].hitInsets)
	end)

	it("lights the row the mouse enters, and unlights it when the mouse leaves", function()
		view:Show()
		FakeUI.Run(view.rows[2], "OnEnter")
		assert.equals(2, view.selected)
		assert.is_true(view.rows[2].Glow.shown)
		FakeUI.Run(view.rows[2], "OnLeave")
		assert.is_nil(view.selected)
		assert.is_false(view.rows[2].Glow.shown)
	end)

	it("closes after a click", function()
		view:Show()
		FakeUI.Run(view.rows[1], "PostClick")
		assert.equals(1, used)
	end)

	it("takes no clicks while it fades out, and keeps the last row lit", function()
		view:Show()
		FakeUI.Run(view.rows[1], "OnEnter")
		view:Hide()
		assert.is_false(view.rows[1]:IsMouseEnabled())
		FakeUI.Run(view.rows[1], "OnLeave")
		assert.equals(1, view.selected)
		assert.is_false(view:IsShown())
		assert.is_true(view.frame:IsOwnShown())

		FakeUI.SetTime(1)
		FakeUI.Update()
		assert.is_false(view.frame:IsOwnShown())
	end)

	it("takes clicks again when it opens", function()
		view:Show()
		view:Hide()
		FakeUI.SetTime(1)
		FakeUI.Update()
		view:Show()
		assert.is_true(view.rows[1]:IsMouseEnabled())
	end)

	it("hides at once with HideNow", function()
		view:Show()
		view:HideNow()
		assert.is_false(view.frame:IsOwnShown())
		assert.is_nil(view.selected)
	end)

	it("wraps long effect text and grows the row", function()
		local long = string.rep("word ", 80)
		view:Render({ Entry(11, "Water", long) }, FOOD)
		assert.equals(ns.ListRow.DETAIL_MAX, view.rows[1].Detail.width)
		assert.truthy(view.heights[1] > 30)
	end)

	it("titles an empty list", function()
		view:Render({}, FOOD)
		assert.equals("No Food & Drink", view.header:GetText())
	end)
end)
