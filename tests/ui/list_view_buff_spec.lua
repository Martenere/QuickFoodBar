local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")
local Buffs = require("tests.helpers.buffs")

-- The list with buff entries (elixirs, scrolls, weapon and camp items): their pills, the list's
-- width, the lit row's tooltip and the step that asks which weapon.
local FOOD = { key = "food", label = "Food & Drink" }

local function Entry(itemID, name, kind)
	return { itemID = itemID, count = 1, name = name, icon = 1, kind = kind, detail = "x" }
end

local FOODS = { Entry(1, "Dumplings", "food"), Entry(2, "Dew", "drink") }
local MAIN, OFF = { slot = 16, name = "Mace", icon = 5 }, { slot = 17, name = "Dagger", icon = 6 }

describe("ListView with buff entries", function()
	local ns, view, used, categories

	before_each(function()
		FakeUI.Install({ cursor = { 500, 600 } })
		ns = Addon.Load({ "Options", "BuffItems", "Categories", "Groups", "ListLayout", "Tween",
			"Chrome", "RowButton", "Skins", "Neutral", "Blizzlike", "Hypermodern", "ListView" })
		ns.Player = { FullColor = function(_, normal) return normal end }
		used = 0
		ns.Options.Init({})
		categories = Buffs.Categories(ns)
		view = ns.ListView.New(function() used = used + 1 end, function() end)
	end)

	after_each(function() FakeUI.Uninstall() end)

	-- The food, then an entry (itemID 100 + its place in Categories) per category in `with`.
	local function Entries(with)
		local entries = { FOODS[1], FOODS[2] }
		for i, category in ipairs(categories) do
			for _, wanted in ipairs(with) do
				if wanted == category then entries[#entries + 1] = Buffs.Entry(category, 100 + i) end
			end
		end
		return entries
	end

	local function Shown()
		local out = {}
		for i = 1, view.used do out[i] = view.rows[i].entry.name end
		return out
	end

	local function TabShown(key) return view.tabs[key] ~= nil and view.tabs[key]:IsOwnShown() end
	local function Right(region) return region.left + region:GetWidth() end

	describe("pills", function()
		it("show for each buff kind with entries, right of Drink in category order, without a count", function()
			for i, category in ipairs(categories) do
				view:Render(Entries({ category, categories[#categories] }), FOOD)
				for _, other in ipairs(categories) do
					assert.equals(other == category or other == categories[#categories], TabShown(other.key), other.key)
				end
				local tab = view.tabs[category.key]
				assert.truthy(tab.left > view.tabs.drink.left)
				assert.equals(category.label, tab.Label:GetText())
				assert.equals("", tab.Count:GetText() or "")
				if i < #categories then assert.truthy(view.tabs[categories[#categories].key].left > tab.left) end
			end
		end)

		it("leave All as it is: food and drink, with their count", function()
			view:Render(Entries(categories), FOOD)
			view:Show()
			assert.same({ "Dumplings", "Dew" }, Shown())
			assert.equals(tostring(#FOODS), view.tabs.all.Count:GetText())
		end)

		it("filter to their kind on click and on hover", function()
			view:Render(Entries(categories), FOOD)
			view:Show()
			for _, category in ipairs(categories) do
				FakeUI.Run(view.tabs[category.key], category == categories[1] and "OnClick" or "OnEnter")
				assert.equals(1, view.used)
				assert.equals(category.key, view.rows[1].entry.kind)
			end
		end)

		it("are skipped by the mouse wheel while hidden", function()
			local last = categories[#categories]
			view:Render(Entries({ last }), FOOD)
			view:Show()
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELUP], "OnClick")
			assert.equals(last.key, view.tab)
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELUP], "OnClick")
			assert.equals("drink", view.tab)
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELDOWN], "OnClick")
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELDOWN], "OnClick")
			assert.equals("all", view.tab)
		end)

		it("go back to All when the shown one loses its last entry while open", function()
			view:Render(Entries(categories), FOOD)
			view:Show()
			view:SetTab(categories[1].key)
			view:Render(Entries({}), FOOD)
			assert.equals("all", view.tab)
			assert.same({ "Dumplings", "Dew" }, Shown())
			assert.is_false(TabShown(categories[1].key))
		end)

		it("start on All at every open", function()
			view:Render(Entries(categories), FOOD)
			view:Show()
			view:SetTab(categories[1].key)
			view:HideNow()
			view:Show()
			assert.same({ "Dumplings", "Dew" }, Shown())
		end)
	end)

	describe("width", function()
		local function Each(fn)
			for _, style in ipairs(ns.Skins.ORDER) do
				ns.Options.db.style = style
				fn(style, ns.Skins.Get(style).metrics)
				view:HideNow()
			end
		end

		it("is the skin's with food and drink only", function()
			Each(function(style, m)
				view:Render(Entries({}), FOOD)
				view:Show()
				assert.equals(m.rowWidth, view.rows[1]:GetWidth(), style)
				assert.equals(m.inset, view.frame:GetWidth() - Right(view.rows[1]), style)
			end)
		end)

		it("grows with the pills when they need more: rows, gear and panel with them, still on screen", function()
			FakeUI.cursor = { 1900, 600 }
			Each(function(style, m)
				view:Render(Entries(categories), FOOD)
				view:Show()
				local last = view.tabs[categories[#categories].key]
				assert.truthy(Right(last) + m.gearSize > view.tabs.all.left + m.rowWidth, style .. ": these pills fit the skin's width")
				assert.truthy(view.gear.left >= Right(last), style)
				assert.truthy(view.rows[1]:GetWidth() > m.rowWidth, style)
				local gap = Right(view.rows[1]) - Right(view.gear)
				assert.truthy(gap >= 0 and gap <= 4, style)
				assert.equals(m.inset, view.frame:GetWidth() - Right(view.rows[1]), style)
				local p = view.frame.points[1]
				assert.truthy(p.x >= 0 and p.x + view.frame:GetWidth() <= UIParent:GetWidth(), style)
			end)
		end)

		it("stays on screen when the first buff items arrive while it is open", function()
			FakeUI.cursor = { 1900, 600 }
			Each(function(style)
				view:Render(Entries({}), FOOD)
				view:Show()
				local before = view.frame:GetWidth()
				view:Render(Entries(categories), FOOD)
				assert.truthy(view.frame:GetWidth() > before, style)
				local p = view.frame.points[1]
				assert.truthy(p.x >= 0 and p.x + view.frame:GetWidth() <= UIParent:GetWidth(), style)
			end)
		end)

		it("is the same on every pill", function()
			Each(function(style)
				view:Render(Entries(categories), FOOD)
				view:Show()
				local width = view.frame:GetWidth()
				for _, tab in ipairs(ns.Groups.Tabs(view.entries)) do
					view:SetTab(tab.key)
					assert.equals(width, view.frame:GetWidth(), style .. " " .. tab.key)
				end
			end)
		end)
	end)

	describe("title and empty text", function()
		it("names the shown pill in the panel title", function()
			ns.Options.db.style = "blizzlike"
			view:Render(Entries(categories), FOOD)
			view:Show()
			for _, tab in ipairs(ns.Groups.Tabs(view.entries)) do
				view:SetTab(tab.key)
				assert.equals(tab.buff and tab.label or FOOD.label, view.panel.Title:GetText())
			end
		end)

		it("says on All what it says with empty bags, when the bags hold only buff items", function()
			view:Render({}, FOOD)
			local empty = view.empty:GetText()
			view:Render({ Buffs.Entry(categories[1], 101) }, FOOD)
			assert.is_true(view.empty:IsOwnShown())
			assert.equals(empty, view.empty:GetText())
		end)
	end)

	describe("tooltip", function()
		local category, itemID

		before_each(function()
			category, itemID = categories[1], 101
			view:Render(Entries(categories), FOOD)
		end)

		local function Tip() return view.tooltip end
		local function TipShown() return Tip() ~= nil and Tip():IsOwnShown() end
		local function LightBuffRow()
			view:SetTab(category.key)
			FakeUI.Run(view.rows[1], "OnEnter")
		end

		it("shows the lit buff row's item in the list's own tooltip, beside the list", function()
			view:Show()
			LightBuffRow()
			assert.is_true(TipShown())
			assert.equals(itemID, Tip().item)
			assert.equals(view.frame, Tip():GetOwner())
			assert.is_false(Tip() == GameTooltip)
			assert.equals(view.frame, Tip().points[1].relativeTo)
			assert.equals("TOPLEFT", Tip().points[1].point)
		end)

		it("goes to the other side when the screen has no room there", function()
			FakeUI.cursor = { 1900, 600 }
			view:Show()
			LightBuffRow()
			assert.equals("TOPRIGHT", Tip().points[1].point)
		end)

		it("hides when the row is unlit, when the pill changes and when the list closes", function()
			view:Show()
			LightBuffRow()
			FakeUI.Run(view.rows[1], "OnLeave")
			assert.is_false(TipShown())
			LightBuffRow()
			view:SetTab("drink") -- the lit row now holds a drink
			assert.is_false(TipShown())
			LightBuffRow()
			view:Hide()
			assert.is_false(TipShown())
			view:HideNow()
			view:Show()
			LightBuffRow()
			view:HideNow()
			assert.is_false(TipShown())
		end)

		it("follows the lit row to another buff pill", function()
			view:Show()
			LightBuffRow()
			view:SetTab(categories[2].key)
			assert.is_true(TipShown())
			assert.equals(view.rows[1].entry.itemID, Tip().item)
			assert.is_false(Tip().item == itemID)
		end)

		it("shows none for a food row", function()
			view:Show()
			FakeUI.Run(view.rows[1], "OnEnter")
			assert.is_false(TipShown())
		end)

		it("is set again after a refresh, and not while the same row stays lit", function()
			view:Show()
			LightBuffRow()
			local sets = Tip().itemSets
			view:Select(view.rows[1])
			assert.equals(sets, Tip().itemSets)
			view:Render(Entries(categories), FOOD)
			assert.equals(sets + 1, Tip().itemSets)
			assert.is_true(TipShown())
		end)

		it("shows none in the preview", function()
			view:ShowPreview()
			LightBuffRow()
			assert.is_false(TipShown())
		end)
	end)

	describe("an item that goes on a weapon", function()
		local category, STONE = nil, 150

		-- The food and one weapon item that can go on `weapons`.
		local function Stone(weapons)
			return { FOODS[1], FOODS[2], Buffs.Entry(category, STONE, { weapons = weapons }) }
		end

		local function Open(weapons)
			view:Render(Stone(weapons), FOOD)
			view:Show()
			view:SetTab(category.key)
		end

		local function Slots()
			local out = {}
			for i, use in ipairs(FakeUI.uses) do out[i] = use.slot or "none" end
			return out
		end

		before_each(function()
			for _, c in ipairs(categories) do
				if c.onWeapon then category = c end
			end
		end)

		it("is applied to the one equipped weapon by a click", function()
			Open({ MAIN })
			FakeUI.Click(view.rows[1])
			assert.same({ { item = "item:" .. STONE, slot = MAIN.slot } }, FakeUI.uses)
			assert.equals(1, used)
		end)

		it("is used as from the bags when no weapon is equipped", function()
			Open({})
			FakeUI.Click(view.rows[1])
			assert.same({ { item = "item:" .. STONE } }, FakeUI.uses)
		end)

		it("with two weapons, uses nothing on a click and shows a row per weapon instead", function()
			Open({ MAIN, OFF })
			FakeUI.Click(view.rows[1])
			assert.same({}, FakeUI.uses)
			assert.equals(0, used)
			assert.same({ MAIN.name, OFF.name }, Shown())
			assert.is_true(view.stepTitle:IsOwnShown())
			assert.truthy(view.stepTitle:GetText():find(Stone({})[3].name, 1, true))
			assert.is_false(TabShown("all"))
		end)

		it("opens the step by the row's key too, and the step rows take keys", function()
			Open({ MAIN, OFF })
			FakeUI.Click(_G[FakeUI.bindings["1"]])
			assert.same({ MAIN.name, OFF.name }, Shown())
			FakeUI.Click(_G[FakeUI.bindings["2"]])
			assert.same({ OFF.slot }, Slots())
		end)

		it("is applied to the picked weapon, then the list closes", function()
			for i, weapon in ipairs({ MAIN, OFF }) do
				Open({ MAIN, OFF })
				FakeUI.Click(view.rows[1])
				FakeUI.Click(view.rows[i])
				assert.same({ item = "item:" .. STONE, slot = weapon.slot }, FakeUI.uses[i])
				assert.equals(i, used)
				view:HideNow()
			end
		end)

		for _, keyMode in ipairs({ "hold", "press" }) do
			it("goes back to the list on a right-click on a step row, with Key behaviour " .. keyMode, function()
				ns.Options.db.keyMode = keyMode
				Open({ MAIN, OFF })
				FakeUI.Click(view.rows[1])
				FakeUI.Click(view.rows[2], "RightButton")
				assert.same({}, FakeUI.uses)
				assert.equals(0, used)
				assert.same({ Stone({})[3].name }, Shown())
				assert.is_true(TabShown(category.key))
				assert.is_false(view.stepTitle:IsOwnShown())
			end)
		end

		it("goes back on Escape in press mode, and the next Escape closes", function()
			ns.Options.db.keyMode = "press"
			Open({ MAIN, OFF })
			FakeUI.Click(view.rows[1])
			FakeUI.Run(_G[FakeUI.bindings.ESCAPE], "OnClick")
			assert.equals(0, used)
			assert.same({ Stone({})[3].name }, Shown())
			FakeUI.Run(_G[FakeUI.bindings.ESCAPE], "OnClick")
			assert.equals(1, used)
		end)

		it("ends the step when the list closes", function()
			Open({ MAIN, OFF })
			FakeUI.Click(view.rows[1])
			view:HideNow()
			view:Show()
			assert.same({ "Dumplings", "Dew" }, Shown())
		end)

		it("keeps the step and the lit weapon through a bag change, each row on its own weapon", function()
			Open({ MAIN, OFF })
			FakeUI.Click(view.rows[1])
			FakeUI.Run(view.rows[2], "OnEnter")
			view:Render(Stone({ MAIN, OFF }), FOOD)
			assert.same({ MAIN.name, OFF.name }, Shown())
			assert.is_true(view.selected == view.rows[2])
			FakeUI.Click(view.rows[2])
			FakeUI.Click(view.rows[1])
			assert.same({ OFF.slot, MAIN.slot }, Slots())
		end)

		it("ends the step when the item is gone, or fewer than two weapons are left", function()
			Open({ MAIN, OFF })
			FakeUI.Click(view.rows[1])
			view:Render(Stone({ MAIN }), FOOD)
			assert.same({ Stone({})[3].name }, Shown())
			FakeUI.Click(view.rows[1])
			assert.same({ MAIN.slot }, Slots())

			view:HideNow()
			Open({ MAIN, OFF })
			FakeUI.Click(view.rows[1])
			view:Render({ FOODS[1], FOODS[2] }, FOOD)
			assert.same({ "Dumplings", "Dew" }, Shown())
			assert.is_false(view.stepTitle:IsOwnShown())
		end)

		for _, weapons in ipairs({ { MAIN }, { MAIN, OFF } }) do
			it("leaves no weapon target on a row that then holds another item (" .. #weapons .. " weapons)", function()
				Open(weapons)
				FakeUI.Run(view.rows[1], "OnEnter")
				view:SetTab("all")
				FakeUI.Click(view.rows[1])
				assert.same({ { item = "item:" .. FOODS[1].itemID } }, FakeUI.uses)
				assert.equals(1, used)
			end)
		end

		describe("in slide mode", function()
			before_each(function() ns.Options.db.selectMode = "slide" end)

			local function Step(n)
				FakeUI.cursor = { 500, view:CursorY() - n * ns.Options.Get("slideStep") }
				FakeUI.Update()
			end

			it("is applied to the one weapon by a click anywhere", function()
				Open({ MAIN })
				FakeUI.Click(view.pick)
				assert.same({ { item = "item:" .. STONE, slot = MAIN.slot } }, FakeUI.uses)
				assert.equals(1, used)
			end)

			it("opens the step on a click, starting on the first weapon, and applies to the lit one", function()
				Open({ MAIN, OFF })
				FakeUI.Click(view.pick)
				assert.same({}, FakeUI.uses)
				assert.equals(0, used)
				assert.same({ MAIN.name, OFF.name }, Shown())
				assert.is_true(view.selected == view.rows[1])
				Step(1)
				assert.is_true(view.selected == view.rows[2])
				FakeUI.Click(view.pick)
				assert.same({ { item = "item:" .. STONE, slot = OFF.slot } }, FakeUI.uses)
				assert.equals(1, used)
			end)

			for _, keyMode in ipairs({ "hold", "press" }) do
				it("goes back on a right-click anywhere, with Key behaviour " .. keyMode, function()
					ns.Options.db.keyMode = keyMode
					Open({ MAIN, OFF })
					FakeUI.Click(view.pick)
					FakeUI.Click(view.pick, "RightButton")
					assert.same({}, FakeUI.uses)
					assert.equals(0, used)
					assert.same({ Stone({})[3].name }, Shown())
				end)
			end

			it("keeps the step and the lit weapon through a bag change", function()
				Open({ MAIN, OFF })
				FakeUI.Click(view.pick)
				Step(1)
				view:Render(Stone({ MAIN, OFF }), FOOD)
				FakeUI.Update()
				assert.is_true(view.selected == view.rows[2])
				FakeUI.Click(view.pick)
				assert.same({ OFF.slot }, Slots())
			end)

			for _, weapons in ipairs({ { MAIN }, { MAIN, OFF } }) do
				it("leaves no weapon target on the click once another item is lit (" .. #weapons .. " weapons)", function()
					Open(weapons)
					view:SetTab("all")
					FakeUI.Click(view.pick)
					assert.same({ { item = "item:" .. FOODS[1].itemID } }, FakeUI.uses)
					assert.equals(1, used)
				end)
			end

			it("takes right-clicks only in a step, in hold mode", function()
				Open({ MAIN, OFF })
				FakeUI.Click(view.pick, "RightButton")
				assert.same({ Stone({})[3].name }, Shown())
				assert.equals(0, used)
			end)
		end)
	end)
end)
