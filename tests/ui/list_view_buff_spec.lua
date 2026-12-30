local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")
local Buffs = require("tests.helpers.buffs")

-- The list with buff entries (elixirs, scrolls, weapon and camp items): the Buffs pill, the kinds'
-- headings, the list's width and height, the lit row's tooltip and the step that asks which weapon.
local FOOD = { key = "food", label = "Food & Drink" }

local function Entry(itemID, name, kind)
	return { itemID = itemID, count = 1, name = name, icon = 1, kind = kind, detail = "x" }
end

local FOODS = { Entry(1, "Dumplings", "food"), Entry(2, "Dew", "drink") }
local MAIN, OFF = { slot = 16, name = "Mace", icon = 5 }, { slot = 17, name = "Dagger", icon = 6 }

describe("ListView with buff entries", function()
	local ns, view, used, categories, pill

	before_each(function()
		FakeUI.Install({ cursor = { 500, 600 } })
		ns = Addon.Load({ "Options", "BuffItems", "Categories", "Groups", "ListLayout", "Tween",
			"Chrome", "RowButton", "Skins", "Neutral", "Blizzlike", "Hypermodern", "ListView" })
		ns.Player = { FullColor = function(_, normal) return normal end }
		used = 0
		ns.Options.Init({})
		categories = Buffs.Categories(ns)
		pill = ns.Groups.BUFFS
		view = ns.ListView.New(function() used = used + 1 end, function() end)
	end)

	after_each(function() FakeUI.Uninstall() end)

	-- The food, then `each` (default 1) entries per category in `with`, in category order. The n-th
	-- entry of a category has itemID n * 100 + its place in Categories.
	local function Entries(with, each)
		local entries = { FOODS[1], FOODS[2] }
		for i, category in ipairs(categories) do
			for _, wanted in ipairs(with) do
				if wanted == category then
					for n = 1, each or 1 do entries[#entries + 1] = Buffs.Entry(category, n * 100 + i) end
				end
			end
		end
		return entries
	end

	local function BuffIDs(entries)
		local out = {}
		for _, entry in ipairs(entries) do
			if entry.buff then out[#out + 1] = entry.itemID end
		end
		return out
	end

	local function Shown()
		local out = {}
		for i = 1, view.used do out[i] = view.rows[i].entry.name end
		return out
	end

	local function ShownIDs()
		local out = {}
		for i = 1, view.used do out[i] = view.rows[i].entry.itemID end
		return out
	end

	-- The headings that show, top down.
	local function Headings()
		local out = {}
		for _, heading in ipairs(view.headings) do
			if heading:IsOwnShown() then out[#out + 1] = heading end
		end
		table.sort(out, function(a, b) return a.top < b.top end)
		return out
	end

	local function TabShown(key) return view.tabs[key] ~= nil and view.tabs[key]:IsOwnShown() end
	local function Right(region) return region.left + region:GetWidth() end
	local function Bottom(region) return region.top + region:GetHeight() end

	-- Every mix of kinds worth a look: one kind, another kind, all of them.
	local function Mixes() return { { categories[1] }, { categories[#categories] }, categories } end

	describe("the Buffs pill", function()
		it("is one pill for any mix of kinds, after Drink, with the number of buff entries", function()
			for _, mix in ipairs(Mixes()) do
				view:Render(Entries(mix), FOOD)
				local shown = 0
				for _, tab in pairs(view.tabs) do
					if tab:IsOwnShown() then shown = shown + 1 end
				end
				assert.equals(#ns.Groups.TABS + 1, shown)
				local tab = view.tabs[pill.key]
				assert.truthy(tab.left > view.tabs.drink.left)
				assert.equals(pill.label, tab.Label:GetText())
				assert.equals(tostring(#mix), tab.Count:GetText())
			end
		end)

		it("is hidden without buff entries", function()
			view:Render(Entries(categories), FOOD)
			view:Render(Entries({}), FOOD)
			assert.is_false(TabShown(pill.key))
		end)

		it("leaves All as it is: food and drink, with their count", function()
			view:Render(Entries(categories), FOOD)
			view:Show()
			assert.same({ "Dumplings", "Dew" }, Shown())
			assert.equals(tostring(#FOODS), view.tabs.all.Count:GetText())
		end)

		it("shows every buff entry in the order given, on click and on hover", function()
			local entries = Entries(categories, 2)
			view:Render(entries, FOOD)
			view:Show()
			for _, script in ipairs({ "OnClick", "OnEnter" }) do
				FakeUI.Run(view.tabs[pill.key], script)
				assert.same(BuffIDs(entries), ShownIDs())
				view:SetTab("all")
			end
		end)

		it("is reached by the mouse wheel, round the ends", function()
			view:Render(Entries({ categories[#categories] }), FOOD)
			view:Show()
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELUP], "OnClick")
			assert.equals(pill.key, view.tab)
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELUP], "OnClick")
			assert.equals("drink", view.tab)
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELDOWN], "OnClick")
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELDOWN], "OnClick")
			assert.equals("all", view.tab)
		end)

		it("is skipped by the mouse wheel while hidden", function()
			view:Render(Entries({}), FOOD)
			view:Show()
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELUP], "OnClick")
			assert.equals("drink", view.tab)
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELDOWN], "OnClick")
			assert.equals("all", view.tab)
		end)

		it("goes back to All when it loses its last entry while open", function()
			view:Render(Entries(categories), FOOD)
			view:Show()
			view:SetTab(pill.key)
			view:Render(Entries({}), FOOD)
			assert.equals("all", view.tab)
			assert.same({ "Dumplings", "Dew" }, Shown())
			assert.is_false(TabShown(pill.key))
		end)

		it("starts on All at every open", function()
			view:Render(Entries(categories), FOOD)
			view:Show()
			view:SetTab(pill.key)
			view:HideNow()
			view:Show()
			assert.same({ "Dumplings", "Dew" }, Shown())
		end)
	end)

	describe("headings", function()
		local function OpenBuffs(entries)
			view:Render(entries, FOOD)
			view:Show()
			view:SetTab(pill.key)
		end

		it("stand above the first row of each kind and below the kind before, with the category's label", function()
			for _, mix in ipairs({ { categories[1], categories[#categories] }, categories }) do
				OpenBuffs(Entries(mix, 2))
				local headings = Headings()
				assert.equals(#mix, #headings)
				for i, category in ipairs(mix) do
					local first = view.rows[2 * i - 1]
					assert.equals(category.key, first.entry.kind)
					assert.equals(category.label, headings[i]:GetText())
					assert.truthy(Bottom(headings[i]) <= first.top)
					if i > 1 then assert.truthy(headings[i].top >= Bottom(view.rows[2 * i - 2])) end
				end
				view:HideNow()
			end
		end)

		it("do not show with one kind", function()
			for _, category in ipairs(categories) do
				OpenBuffs(Entries({ category }, 2))
				assert.equals(0, #Headings(), category.key)
				view:HideNow()
			end
		end)

		it("do not show on the other pills, nor in the step that asks which weapon", function()
			local entries = Entries(categories)
			for _, entry in ipairs(entries) do
				if entry.buff and ns.Categories.Get(entry.kind).onWeapon then entry.weapons = { MAIN, OFF } end
			end
			OpenBuffs(entries)
			assert.truthy(#Headings() > 0)
			for _, tab in ipairs(ns.Groups.TABS) do
				view:SetTab(tab.key)
				assert.equals(0, #Headings(), tab.key)
			end
			view:SetTab(pill.key)
			for i = 1, view.used do
				if view.rows[i].entry.weapons then
					FakeUI.Click(view.rows[i])
					break
				end
			end
			assert.same({ MAIN.name, OFF.name }, Shown())
			assert.equals(0, #Headings())
		end)

		it("take the accent colour the player chose, in Hypermodern", function()
			ns.Options.db.style = "hypermodern"
			for name in pairs(ns.Options.ACCENTS) do
				ns.Options.db.accentColor = name
				OpenBuffs(Entries(categories))
				assert.same(ns.Options.Accent(), Headings()[1].textColor, name)
				view:HideNow()
			end
		end)

		it("go when their kind goes", function()
			OpenBuffs(Entries(categories))
			view:Render(Entries({ categories[1], categories[2] }), FOOD)
			assert.equals(2, #Headings())
			view:Render(Entries({ categories[1] }), FOOD)
			assert.equals(0, #Headings())
		end)

		it("are not made for entries without a group", function()
			local entries = Entries(categories)
			for _, entry in ipairs(entries) do entry.group = nil end
			OpenBuffs(entries)
			assert.equals(0, #Headings())
			assert.same(BuffIDs(entries), ShownIDs())
		end)
	end)

	describe("rows under the Buffs pill", function()
		local function Each(fn)
			for _, style in ipairs(ns.Skins.ORDER) do
				ns.Options.db.style = style
				fn(style)
				view:HideNow()
			end
		end

		it("are lower than any food row, and the rows of the other pills stay as they were", function()
			Each(function(style)
				view:Render(Entries(categories, 2), FOOD)
				view:Show()
				local food = math.huge
				for i = 1, view.used do food = math.min(food, view.rows[i]:GetHeight()) end
				view:SetTab(pill.key)
				for i = 1, view.used do assert.truthy(view.rows[i]:GetHeight() < food, style .. " row " .. i) end
				view:SetTab("all")
				for i = 1, view.used do assert.truthy(view.rows[i]:GetHeight() >= food, style .. " row " .. i) end
			end)
		end)

		it("are full rows again in the step that asks which weapon", function()
			Each(function(style)
				local entries = Entries(categories)
				for _, entry in ipairs(entries) do
					if entry.buff and ns.Categories.Get(entry.kind).onWeapon then entry.weapons = { MAIN, OFF } end
				end
				view:Render(entries, FOOD)
				view:Show()
				view:SetTab(pill.key)
				local slim = view.rows[1]:GetHeight()
				for i = 1, view.used do
					if view.rows[i].entry.weapons then
						FakeUI.Click(view.rows[i])
						break
					end
				end
				assert.same({ MAIN.name, OFF.name }, Shown())
				for i = 1, view.used do assert.truthy(view.rows[i]:GetHeight() > slim, style) end
			end)
		end)

		it("take the number keys in order, across the kinds", function()
			local entries = Entries(categories)
			view:Render(entries, FOOD)
			view:Show()
			view:SetTab(pill.key)
			for i, id in ipairs(BuffIDs(entries)) do
				FakeUI.Click(_G[FakeUI.bindings[tostring(i)]])
				assert.equals("item:" .. id, FakeUI.uses[i].item)
			end
		end)

		it("are stepped over one by one in slide mode: a heading is no step", function()
			ns.Options.db.selectMode = "slide"
			view:Render(Entries(categories, 2), FOOD)
			view:Show()
			view:SetTab(pill.key)
			assert.truthy(#Headings() > 0)
			for i = 1, view.used do
				assert.is_true(view.selected == view.rows[i], "row " .. i)
				FakeUI.cursor = { 500, view:CursorY() - ns.Options.Get("slideStep") }
				FakeUI.Update()
			end
		end)

		it("leave no strip between them that no row takes clicks on, headings included", function()
			Each(function(style)
				view:Render(Entries(categories, 2), FOOD)
				view:Show()
				view:SetTab(pill.key)
				local headings = Headings()
				assert.truthy(#headings > 0, style)
				-- A row takes clicks from HitTop to HitBottom (depths from the list's top).
				local function HitTop(row) return row.top + row.hitInsets[3] end
				local function HitBottom(row) return Bottom(row) - row.hitInsets[4] end
				assert.truthy(HitTop(view.rows[1]) <= headings[1].top, style)
				for i = 2, view.used do
					assert.truthy(HitTop(view.rows[i]) <= HitBottom(view.rows[i - 1]), style .. " row " .. i)
				end
			end)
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

		-- From now on every pill shows a count of many digits, so the pills need more than the skin's
		-- width.
		local function LongCounts()
			local counts = ns.Groups.Counts
			ns.Groups.Counts = function(entries)
				local out = counts(entries)
				for key, n in pairs(out) do out[key] = n * 10 ^ 9 end
				return out
			end
		end

		local function OnScreen()
			local p = view.frame.points[1]
			return p.x >= 0 and p.x + view.frame:GetWidth() <= UIParent:GetWidth()
		end

		it("is the skin's with food and drink only", function()
			Each(function(style, m)
				view:Render(Entries({}), FOOD)
				view:Show()
				assert.equals(m.rowWidth, view.rows[1]:GetWidth(), style)
				assert.equals(m.inset, view.frame:GetWidth() - Right(view.rows[1]), style)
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

		it("grows with the pills when they need more: rows, gear and panel with them, still on screen", function()
			FakeUI.cursor = { 1900, 600 }
			LongCounts()
			Each(function(style, m)
				view:Render(Entries(categories), FOOD)
				view:Show()
				local last = view.tabs[pill.key]
				assert.truthy(Right(last) + m.gearSize > view.tabs.all.left + m.rowWidth, style .. ": these pills fit the skin's width")
				assert.truthy(view.gear.left >= Right(last), style)
				assert.truthy(view.rows[1]:GetWidth() > m.rowWidth, style)
				local gap = Right(view.rows[1]) - Right(view.gear)
				assert.truthy(gap >= 0 and gap <= 4, style)
				assert.equals(m.inset, view.frame:GetWidth() - Right(view.rows[1]), style)
				assert.is_true(OnScreen(), style)
			end)
		end)

		it("stays on screen when it grows while it is open", function()
			FakeUI.cursor = { 1900, 600 }
			local counts = ns.Groups.Counts
			Each(function(style)
				ns.Groups.Counts = counts
				view:Render(Entries({}), FOOD)
				view:Show()
				local before = view.frame:GetWidth()
				LongCounts()
				view:Render(Entries(categories), FOOD)
				assert.truthy(view.frame:GetWidth() > before, style)
				assert.is_true(OnScreen(), style)
			end)
		end)
	end)

	describe("height", function()
		local function Top() return view.frame.points[1].y end
		local function Foot() return Top() - view.frame:GetHeight() end

		-- More buff rows than food rows: Buffs is the taller list.
		local function OpenTall(opts)
			view:Render(Entries(categories, 3), FOOD)
			view:Show(opts)
		end

		it("moves the list up when Buffs is taller than the room below, and leaves it there on a shorter pill", function()
			FakeUI.cursor = { 500, 30 }
			OpenTall()
			local top, height = Top(), view.frame:GetHeight()
			view:SetTab(pill.key)
			assert.truthy(view.frame:GetHeight() > height)
			assert.truthy(Top() > top)
			assert.truthy(Foot() >= 0 and Top() <= UIParent:GetHeight())
			local moved = Top()
			view:SetTab("all")
			assert.equals(moved, Top())
		end)

		it("is placed afresh at the next open", function()
			FakeUI.cursor = { 500, 30 }
			OpenTall()
			local top = Top()
			view:SetTab(pill.key)
			view:HideNow()
			view:Show()
			assert.equals(top, Top())
		end)

		it("moves nothing when there is room below", function()
			FakeUI.cursor = { 500, 900 }
			OpenTall()
			local top = Top()
			for _, tab in ipairs(ns.Groups.Tabs(view.entries)) do
				view:SetTab(tab.key)
				assert.equals(top, Top(), tab.key)
			end
		end)

		it("opened above an action bar, does not grow down over the bar", function()
			local anchor = { frame = CreateFrame("Button", nil, UIParent), centerX = 960, top = 100, bottom = 40 }
			anchor.frame.mouseOver = true
			OpenTall({ anchor = anchor, press = true })
			local foot = Foot()
			assert.truthy(foot >= anchor.top)
			view:SetTab(pill.key)
			assert.equals(foot, Foot())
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
			view:SetTab(pill.key)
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

		it("follows the lit row to another buff row", function()
			view:Show()
			LightBuffRow()
			FakeUI.Run(view.rows[2], "OnEnter")
			assert.is_true(TipShown())
			assert.equals(view.rows[2].entry.itemID, Tip().item)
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
			view:SetTab(pill.key)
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
				assert.is_true(TabShown(pill.key))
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

		for _, afterUse in ipairs({ "buffs", "open" }) do
			describe("with After using an item set to stay open (" .. afterUse .. ")", function()
				before_each(function() ns.Options.db.afterUse = afterUse end)

				-- `weapon` carrying a stone or an oil already.
				local function Enchanted(weapon)
					return { slot = weapon.slot, name = weapon.name, icon = weapon.icon, enchanted = true }
				end

				it("stays open after it went on the one bare weapon", function()
					Open({ MAIN })
					FakeUI.Click(view.rows[1])
					assert.same({ MAIN.slot }, Slots())
					assert.equals(0, used)
				end)

				it("closes when no weapon is equipped, and when the one weapon carries an effect already", function()
					Open({})
					FakeUI.Click(view.rows[1])
					assert.equals(1, used)
					view:HideNow()
					Open({ Enchanted(MAIN) })
					FakeUI.Click(view.rows[1])
					assert.equals(2, used)
					assert.equals(2, #FakeUI.uses)
				end)

				it("applied to a bare weapon in the step, stays open, back on the Buffs list", function()
					Open({ MAIN, Enchanted(OFF) })
					FakeUI.Click(view.rows[1])
					FakeUI.Click(view.rows[1])
					assert.same({ MAIN.slot }, Slots())
					assert.equals(0, used)
					assert.same({ Stone({})[3].name }, Shown())
					assert.equals(pill.key, view.tab)
					assert.is_true(TabShown(pill.key))
					assert.is_false(view.stepTitle:IsOwnShown())
				end)

				it("applied in the step to a weapon that carries an effect already, closes", function()
					Open({ MAIN, Enchanted(OFF) })
					FakeUI.Click(view.rows[1])
					FakeUI.Click(view.rows[2])
					assert.same({ OFF.slot }, Slots())
					assert.equals(1, used)
				end)

				it("in slide mode, applied in the step to the lit bare weapon, stays open on the Buffs list", function()
					ns.Options.db.selectMode = "slide"
					Open({ MAIN, OFF })
					FakeUI.Click(view.pick)
					FakeUI.Click(view.pick)
					assert.same({ MAIN.slot }, Slots())
					assert.equals(0, used)
					assert.same({ Stone({})[3].name }, Shown())
				end)
			end)
		end
	end)

	describe("an item of a category that always closes the list on use", function()
		it("closes it whatever After using an item says", function()
			local closing = 0
			for _, category in ipairs(categories) do
				if category.closesOnUse then
					closing = closing + 1
					for afterUse in pairs(ns.Options.CHOICES.afterUse) do
						used = 0
						ns.Options.db.afterUse = afterUse
						view:Render({ FOODS[1], Buffs.Entry(category, 300, { closesOnUse = true }) }, FOOD)
						view:Show()
						view:SetTab(pill.key)
						FakeUI.Click(view.rows[1])
						assert.equals(1, used, category.key .. ", " .. afterUse)
						view:HideNow()
					end
				end
			end
			assert.truthy(closing > 0)
		end)
	end)
end)

describe("ListView's step that asks which weapon, when one weapon carries an effect", function()
	local ns, view, category
	local STONE = 150

	before_each(function()
		FakeUI.Install({ cursor = { 500, 600 } })
		ns = Addon.Load({ "Options", "BuffItems", "Categories", "Groups", "ListLayout", "Tween",
			"Chrome", "RowButton", "Skins", "Neutral", "Blizzlike", "Hypermodern", "ListView" })
		ns.Player = { FullColor = function(_, normal) return normal end }
		ns.Options.Init({})
		for _, c in ipairs(Buffs.Categories(ns)) do
			if c.onWeapon then category = c end
		end
		view = ns.ListView.New(function() end, function() end)
	end)

	after_each(function() FakeUI.Uninstall() end)

	-- The step's rows for two weapons, of which those in `enchanted` carry an effect: per row its
	-- weapon's slot and the colours of its name and icon.
	local function Step(enchanted, dimWhenFull)
		local weapons = {}
		for i, weapon in ipairs({ MAIN, OFF }) do
			weapons[i] = { slot = weapon.slot, name = weapon.name, icon = weapon.icon, enchanted = enchanted[weapon.slot] or false }
		end
		view:Render({ Buffs.Entry(category, STONE, { weapons = weapons, dimWhenFull = dimWhenFull }) }, FOOD)
		view:Show()
		view:SetTab(ns.Groups.BUFFS.key)
		FakeUI.Click(view.rows[1])
		local rows = {}
		for i = 1, view.used do
			local row = view.rows[i]
			rows[row.entry.targetSlot] = table.concat(row.Name.textColor, ",") .. " " .. table.concat(row.Icon.vertexColor, ",")
		end
		view:HideNow()
		return rows
	end

	it("greys that weapon's row and not the other, in every style", function()
		for _, style in ipairs(ns.Skins.ORDER) do
			ns.Options.db.style = style
			local plain = Step({}, true)
			for _, weapon in ipairs({ MAIN, OFF }) do
				local other = weapon == MAIN and OFF or MAIN
				local rows = Step({ [weapon.slot] = true }, true)
				assert.is_false(plain[weapon.slot] == rows[weapon.slot], style)
				assert.equals(plain[other.slot], rows[other.slot], style)
			end
		end
	end)

	it("greys no row when the player turned the grey off", function()
		assert.same(Step({}, false), Step({ [MAIN.slot] = true }, false))
	end)

	it("still applies the item to a grey weapon", function()
		view:Render({ Buffs.Entry(category, STONE, { dimWhenFull = true, weapons = {
			{ slot = MAIN.slot, name = MAIN.name, icon = MAIN.icon, enchanted = true }, OFF } }) }, FOOD)
		view:Show()
		view:SetTab(ns.Groups.BUFFS.key)
		FakeUI.Click(view.rows[1])
		FakeUI.Click(view.rows[1])
		assert.same({ { item = "item:" .. STONE, slot = MAIN.slot } }, FakeUI.uses)
	end)
end)
