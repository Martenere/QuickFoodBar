local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

local FOOD = { key = "food", label = "Food & Drink" }

local function Entry(itemID, name, kind, detail)
	return { itemID = itemID, count = 1, name = name, icon = 1, kind = kind, detail = detail or "x" }
end

local ENTRIES = { Entry(1, "Dumplings", "food"), Entry(2, "Dew", "drink"), Entry(3, "Quail", "food"), Entry(4, "Milk", "drink") }

describe("ListView", function()
	local ns, view, used, settings

	before_each(function()
		FakeUI.Install({ cursor = { 500, 600 } })
		ns = Addon.Load({ "Options", "Groups", "ListLayout", "Tween",
			"Chrome", "RowButton", "Skins", "Neutral", "Blizzlike", "Hypermodern", "ListView" })
		ns.Player = { FullColor = function(_, normal) return normal end }
		used, settings = 0, 0
		ns.Options.Init({})
		view = ns.ListView.New(function() used = used + 1 end, function() settings = settings + 1 end)
		view:Render(ENTRIES, FOOD)
	end)

	after_each(function() FakeUI.Uninstall() end)

	local function Shown()
		local out = {}
		for i = 1, view.used do out[i] = view.rows[i].entry.name end
		return out
	end

	it("makes each row a secure button that uses its item on left-button release", function()
		local row = view.rows[1]
		assert.equals("SecureActionButtonTemplate", row.template)
		assert.equals("item", row:GetAttribute("type1"))
		assert.equals("item:1", row:GetAttribute("item"))
		assert.is_false(row:GetAttribute("useOnKeyDown"))
		assert.same({ "LeftButtonUp" }, row.clicks)
		assert.equals("item:2", view.rows[2]:GetAttribute("item"))
	end)

	it("hides rows it no longer needs", function()
		view:Render({ Entry(1, "Dumplings", "food") }, FOOD)
		assert.is_true(view.rows[1]:IsOwnShown())
		assert.is_false(view.rows[2]:IsOwnShown())
	end)

	it("opens with the first row's icon under the cursor, below the tabs", function()
		view:Show()
		local p = view.frame.points[1]
		assert.equals(UIParent, p.relativeTo)
		assert.equals(500, p.x + view.rows[1].left + ns.Skins.Get("neutral").metrics.cursorInset)
		assert.equals(600, p.y - view.rows[1].top - view.rows[1]:GetHeight() / 2)
		assert.truthy(view.rows[1].top > 0)
	end)

	it("opens at the fixed position: the middle of the screen plus openX, openY", function()
		ns.Options.db.openAt = "fixed"
		view:Show()
		local p = view.frame.points[1]
		assert.equals(1920 / 2, p.x + view.frame:GetWidth() / 2)
		assert.equals(1080 / 2, p.y - view.rows[1].top - view.rows[1]:GetHeight() / 2)
		view:HideNow()
		ns.Options.db.openX, ns.Options.db.openY = -300, 100
		view:Show()
		p = view.frame.points[1]
		assert.equals(1920 / 2 - 300, p.x + view.frame:GetWidth() / 2)
		assert.equals(1080 / 2 + 100, p.y - view.rows[1].top - view.rows[1]:GetHeight() / 2)
	end)

	describe("opened from the action bar button", function()
		local anchor

		before_each(function()
			anchor = { frame = CreateFrame("Button", nil, UIParent), centerX = 960, top = 100, bottom = 40 }
		end)

		local function OpensByTheBar()
			for openAt in pairs(ns.Options.CHOICES.openAt) do
				ns.Options.db.openAt = openAt
				view:Show({ anchor = anchor, press = true })
				local p = view.frame.points[1]
				assert.equals(960, p.x + view.frame:GetWidth() / 2, openAt)
				assert.equals(106, p.y - view.frame:GetHeight(), openAt)
				view:HideNow()
			end
		end

		local function OpensLikeTheKey()
			view:Show()
			local want = view.frame.points[1]
			view:HideNow()
			view:Show({ anchor = anchor, press = true })
			local p = view.frame.points[1]
			assert.equals(want.x, p.x)
			assert.equals(want.y, p.y)
			view:HideNow()
		end

		it("clicked, opens just above the button's bar, centred on the button, when the list follows the mouse", function()
			anchor.frame.mouseOver = true
			ns.Options.db.openAt = "mouse"
			view:Show({ anchor = anchor, press = true })
			local p = view.frame.points[1]
			assert.equals(960, p.x + view.frame:GetWidth() / 2)
			assert.equals(106, p.y - view.frame:GetHeight())
		end)

		it("clicked, opens at the fixed spot when the list has one", function()
			anchor.frame.mouseOver = true
			ns.Options.db.openAt = "fixed"
			ns.Options.db.openX, ns.Options.db.openY = -300, 100
			OpensLikeTheKey()
		end)

		it("opens by the bar when set to always open there, clicked or pressed by its hotkey", function()
			ns.Options.db.buttonByBar = true
			OpensByTheBar()
			anchor.frame.mouseOver = true
			OpensByTheBar()
		end)

		it("pressed by its hotkey, opens where the list position says, like the key", function()
			for openAt in pairs(ns.Options.CHOICES.openAt) do
				ns.Options.db.openAt = openAt
				ns.Options.db.openX, ns.Options.db.openY = -300, 100
				OpensLikeTheKey()
			end
		end)

		it("stays open like press mode, and leaves a click on the button to the macro", function()
			view.watchClicks = true
			view:Show({ anchor = anchor, press = true })
			assert.equals("QuickFoodBarClose", FakeUI.bindings.ESCAPE)
			anchor.frame.mouseOver = true
			FakeUI.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
			assert.equals(0, used)
			anchor.frame.mouseOver = false
			FakeUI.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
			assert.equals(1, used)
		end)

		it("forgets the button on the next normal open", function()
			view:Show({ anchor = anchor, press = true })
			view:HideNow()
			view:Show()
			assert.is_nil(view.anchor)
			assert.is_nil(FakeUI.bindings.ESCAPE)
		end)
	end)

	describe("tabs", function()
		it("filter on click", function()
			view:Show()
			FakeUI.Run(view.tabs.drink, "OnClick")
			assert.same({ "Dew", "Milk" }, Shown())
		end)

		it("filter when the mouse enters a tab", function()
			view:Show()
			FakeUI.Run(view.tabs.food, "OnEnter")
			assert.same({ "Dumplings", "Quail" }, Shown())
			FakeUI.Run(view.tabs.all, "OnEnter")
			assert.same({ "Dumplings", "Dew", "Quail", "Milk" }, Shown())
		end)

		it("change with the mouse wheel anywhere while open, round the ends", function()
			view:Show()
			assert.equals("QuickFoodBarTabLeft", FakeUI.bindings.MOUSEWHEELUP)
			assert.equals("QuickFoodBarTabRight", FakeUI.bindings.MOUSEWHEELDOWN)
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELDOWN], "OnClick")
			assert.equals("food", view.tab)
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELUP], "OnClick")
			FakeUI.Run(_G[FakeUI.bindings.MOUSEWHEELUP], "OnClick")
			assert.equals("drink", view.tab)
		end)

		it("give the mouse wheel back on close", function()
			view:Show()
			view:Hide()
			assert.is_nil(FakeUI.bindings.MOUSEWHEELUP)
		end)

		it("show the count per tab", function()
			assert.equals("4", view.tabs.all.Count:GetText())
			assert.equals("2", view.tabs.drink.Count:GetText())
		end)

		it("start on All at every open", function()
			view:Show()
			FakeUI.Run(view.tabs.drink, "OnClick")
			view:HideNow()
			view:Show()
			assert.same({ "Dumplings", "Dew", "Quail", "Milk" }, Shown())
		end)
	end)

	describe("hotkeys", function()
		it("bind keys 1-n to the rows while open, and free them on close", function()
			view:Show()
			assert.equals("QuickFoodBarNeutralRow1", FakeUI.bindings["1"])
			assert.equals("QuickFoodBarNeutralRow4", FakeUI.bindings["4"])
			assert.is_nil(FakeUI.bindings["5"])
			view:Hide()
			assert.same({}, FakeUI.bindings)
		end)

		it("follow the filter", function()
			view:Show()
			FakeUI.Run(view.tabs.drink, "OnClick")
			assert.equals("Dew", view.rows[1].entry.name)
			assert.equals("QuickFoodBarNeutralRow1", FakeUI.bindings["1"])
			assert.is_nil(FakeUI.bindings["3"])
		end)

		it("show on a cap left of the row, and a click on the cap uses the row", function()
			view:Show()
			assert.is_true(view.rows[1].KeyCap:IsOwnShown())
			assert.equals("1", view.rows[1].Key:GetText())
			assert.equals(ns.Skins.Get("neutral").metrics.keySpace, view.rows[1].left)
			assert.same({ -ns.Skins.Get("neutral").metrics.keySpace, 0, 0, -2 }, view.rows[1].hitInsets)
		end)

		it("stop at 9; later rows have no cap but line up", function()
			local many = {}
			for i = 1, 10 do many[i] = Entry(i, "Food " .. i, "food") end
			view:Render(many, FOOD)
			assert.is_false(view.rows[10].KeyCap:IsOwnShown())
			assert.equals(view.rows[1].left, view.rows[10].left)
			assert.same({ 0, 0, 0, -2 }, view.rows[10].hitInsets)
		end)
	end)

	it("lights the row the mouse enters, and unlights it when the mouse leaves", function()
		view:Show()
		FakeUI.Run(view.rows[2], "OnEnter")
		assert.is_true(view.selected == view.rows[2])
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
		assert.is_false(view.tabs.food:IsMouseEnabled())
		FakeUI.Run(view.rows[1], "OnLeave")
		assert.is_true(view.selected == view.rows[1])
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

	it("hides at once with HideNow, and frees the keys", function()
		view:Show()
		view:HideNow()
		assert.is_false(view.frame:IsOwnShown())
		assert.is_nil(view.selected)
		assert.same({}, FakeUI.bindings)
	end)

	it("wraps long effect text and grows the row", function()
		view:Render({ Entry(1, "Dumplings", "food", string.rep("word ", 80)) }, FOOD)
		assert.truthy(view.rows[1].Detail.width > 0)
		assert.truthy(view.rows[1]:GetHeight() > 60)
	end)

	describe("style", function()
		it("uses the Neutral skin by default", function()
			view:Show()
			assert.equals("neutral", view.skin.key)
			assert.truthy(view.rows[1]:GetName():find("Neutral", 1, true))
		end)

		it("switches to another skin's own rows and tabs at the next open, and hides the old ones", function()
			view:Show()
			local neutralRow, neutralTab = view.rows[1], view.tabs.all
			view:HideNow()
			ns.Options.db.style = "hypermodern"
			view:Show()
			assert.equals("hypermodern", view.skin.key)
			assert.is_false(view.rows[1] == neutralRow)
			assert.is_false(neutralRow:IsOwnShown())
			assert.is_false(neutralTab:IsOwnShown())
			assert.equals("Dumplings", view.rows[1].Name:GetText())
			assert.equals("QuickFoodBarHypermodernRow1", FakeUI.bindings["1"])
		end)

		it("Hypermodern rows fade to more see-through on the right, and tab text has no shadow", function()
			ns.Options.db.style = "hypermodern"
			view:Show()
			local g = view.rows[1].Bg[1].gradient
			assert.equals("HORIZONTAL", g[1])
			assert.truthy(g[2].a > g[3].a)
			assert.same({ 0, 0 }, view.tabs.all.Label.shadow)
		end)

		it("uses the skin's sizes: row width, panel inset and title", function()
			ns.Options.db.style = "blizzlike"
			view:Show()
			local m = ns.Skins.Get("blizzlike").metrics
			assert.equals(m.rowWidth, view.rows[1]:GetWidth())
			assert.equals(m.inset, view.rows[1].left)
			assert.equals(m.inset + m.titleHeight, view.tabs.all.top)
			assert.is_true(view.panel:IsOwnShown())
			assert.equals("Food & Drink", view.panel.Title:GetText())
			assert.same({ 0, 0, 0, 0 }, view.rows[1].hitInsets) -- hotkey on the icon: no room outside
		end)
	end)

	describe("gear", function()
		it("sits at the end of the tab line and opens the settings on click", function()
			view:Show()
			assert.is_true(view.gear:IsOwnShown())
			assert.equals(view.tabs.all.top, view.gear.top - (ns.Skins.Get("neutral").metrics.tabHeight - view.gear:GetHeight()) / 2)
			FakeUI.Run(view.gear, "OnClick")
			assert.equals(1, settings)
		end)

		it("lines up its right edge with the rows' right edge", function()
			view:Show()
			local rowRight = view.rows[1].left + view.rows[1]:GetWidth()
			local gearRight = view.gear.left + view.gear:GetWidth()
			assert.truthy(rowRight - gearRight >= 0 and rowRight - gearRight <= 4)
		end)

		it("uses a Blizzard gear atlas when the client has one", function()
			C_Texture = { GetAtlasInfo = function() return {} end }
			local tex = view.frame:CreateTexture()
			local atlas = ns.ListView.SetGearArt(tex)
			assert.truthy(atlas)
			assert.equals(atlas, tex.atlas)
			C_Texture = nil
		end)

		it("takes the skin's hover colour on hover, and goes back on leave", function()
			local gear = ns.Skins.Get("neutral").gear
			local idle = view.gear.Icon.vertexColor
			FakeUI.Run(view.gear, "OnEnter")
			assert.same({ gear.hover[1], gear.hover[2], gear.hover[3] }, view.gear.Icon.vertexColor)
			FakeUI.Run(view.gear, "OnLeave")
			assert.same(idle, view.gear.Icon.vertexColor)
		end)

		it("takes clicks in slide mode, above the pick button", function()
			ns.Options.db.selectMode = "slide"
			view:Show()
			assert.is_true(view.gear:IsMouseEnabled())
			assert.truthy(view.gear:GetFrameLevel() > view.pick:GetFrameLevel())
		end)
	end)

	describe("free mode", function()
		it("hides the pick button and lets the rows take the mouse", function()
			view:Show()
			assert.is_false(view.pick:IsOwnShown())
			assert.is_true(view.rows[1]:IsMouseEnabled())
			assert.is_true(view.tabs.food:IsMouseEnabled())
		end)
	end)

	describe("slide mode", function()
		before_each(function() ns.Options.db.selectMode = "slide" end)

		it("opens with the first row lit, and the pick button set to use it", function()
			view:Show()
			assert.is_true(view.selected == view.rows[1])
			assert.is_true(view.pick:IsOwnShown())
			assert.is_true(view.pick:IsMouseEnabled())
			assert.equals("item", view.pick:GetAttribute("type1"))
			assert.equals("item:1", view.pick:GetAttribute("item"))
		end)

		it("lights the next row per step the mouse moves down, and stops at the ends", function()
			ns.Options.db.slideStep = 20
			view:Show()
			FakeUI.cursor = { 500, 600 - 20 }
			FakeUI.Update()
			assert.is_true(view.selected == view.rows[2])
			assert.equals("item:2", view.pick:GetAttribute("item"))
			FakeUI.cursor = { 500, 600 - 500 }
			FakeUI.Update()
			assert.is_true(view.selected == view.rows[4])
			FakeUI.cursor = { 500, 900 }
			FakeUI.Update()
			assert.is_true(view.selected == view.rows[1])
		end)

		it("lets rows and tabs take no mouse; the wheel still changes tab", function()
			view:Show()
			assert.is_false(view.rows[1]:IsMouseEnabled())
			assert.is_false(view.tabs.food:IsMouseEnabled())
			FakeUI.Run(QuickFoodBarTabRight, "OnClick")
			assert.equals("food", view.tab)
			assert.is_false(view.rows[1]:IsMouseEnabled())
		end)

		it("moves one row per slideStep, 32 by default", function()
			view:Show()
			FakeUI.cursor = { 500, 600 - 31 }
			FakeUI.Update()
			assert.is_true(view.selected == view.rows[1])
			FakeUI.cursor = { 500, 600 - 32 }
			FakeUI.Update()
			assert.is_true(view.selected == view.rows[2])
		end)

		it("starts again from the first row after a tab change", function()
			view:Show()
			FakeUI.cursor = { 500, 560 }
			FakeUI.Update()
			FakeUI.Run(QuickFoodBarTabRight, "OnClick")
			assert.is_true(view.selected == view.rows[1])
			assert.equals("item:1", view.pick:GetAttribute("item"))
		end)

		it("closes after a click anywhere, and takes no clicks while it fades", function()
			view:Show()
			FakeUI.Run(view.pick, "PostClick")
			assert.equals(1, used)
			view:Hide()
			assert.is_false(view.pick:IsMouseEnabled())
		end)
	end)

	describe("press mode", function()
		before_each(function() ns.Options.db.keyMode = "press" end)

		it("uses a row on left-click as in hold mode; a right-click on a row closes", function()
			view:Show()
			local row = view.rows[1]
			assert.same({ "LeftButtonUp", "RightButtonUp" }, row.clicks)
			assert.equals("item", row:GetAttribute("type1"))
			assert.is_nil(row:GetAttribute("type2"))
			FakeUI.Run(row, "PostClick", "RightButton")
			assert.equals(1, used)
		end)

		it("closes on a mouse press outside the list, and lets the click reach the world", function()
			view.watchClicks = true
			view:Show()
			assert.is_false(view.pick:IsOwnShown()) -- nothing blocks the world
			view.frame.mouseOver = true
			FakeUI.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
			assert.equals(0, used)
			view.frame.mouseOver = false
			FakeUI.Fire("GLOBAL_MOUSE_DOWN", "RightButton")
			assert.equals(1, used)
		end)

		it("stops watching clicks once it closes", function()
			view.watchClicks = true
			view:Show()
			view:Hide()
			FakeUI.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
			assert.equals(0, used)
		end)

		it("without the mouse-press event, closes on any click outside the rows", function()
			view.watchClicks = false
			view:Show()
			local pick = view.pick
			assert.is_true(pick:IsOwnShown())
			assert.is_true(pick:IsMouseEnabled())
			assert.is_nil(pick:GetAttribute("type1"))
			assert.truthy(pick:GetFrameLevel() < view.rows[1]:GetFrameLevel() + 1)
			FakeUI.Run(pick, "PostClick", "LeftButton")
			assert.equals(1, used)
		end)

		it("closes on Escape; 1-9 left-click the rows", function()
			view:Show()
			assert.equals("QuickFoodBarClose", FakeUI.bindings.ESCAPE)
			FakeUI.Run(QuickFoodBarClose, "OnClick")
			assert.equals(1, used)
		end)

		it("with Slide select, left-click anywhere uses the lit row and right-click closes", function()
			ns.Options.db.selectMode = "slide"
			view:Show()
			assert.equals("item", view.pick:GetAttribute("type1"))
			assert.is_nil(view.pick:GetAttribute("type2"))
			assert.equals("item:1", view.pick:GetAttribute("item"))
			assert.same({ "LeftButtonUp", "RightButtonUp" }, view.pick.clicks)
			FakeUI.Run(view.pick, "PostClick", "RightButton")
			assert.equals(1, used)
		end)

		it("goes back to left-click use in hold mode", function()
			view:Show()
			view:HideNow()
			ns.Options.db.keyMode = "hold"
			view:Show()
			assert.equals("item", view.rows[1]:GetAttribute("type1"))
			assert.same({ "LeftButtonUp" }, view.rows[1].clicks)
			assert.is_nil(FakeUI.bindings.ESCAPE)
			assert.is_false(view.pick:IsOwnShown())
			assert.is_nil(view.frame.events and view.frame.events.GLOBAL_MOUSE_DOWN)
		end)
	end)

	describe("with Show instantly on", function()
		-- Where every placed part sits, as "x,y" per part.
		local function Points()
			local out = {}
			for i, region in ipairs(view.placed) do
				local p = region.points[1]
				out[i] = p.x .. "," .. p.y
			end
			return out
		end

		it("shows the whole list at once in every style, where the open animation ends", function()
			for key in pairs(ns.Skins.list) do
				ns.Options.db.style, ns.Options.db.instant = key, false
				FakeUI.SetTime(0)
				view:Show()
				FakeUI.SetTime(1)
				FakeUI.Update()
				local settled = Points()
				view:HideNow()

				ns.Options.db.instant = true
				FakeUI.SetTime(2)
				view:Show()
				assert.equals(1, view.frame:GetAlpha(), key)
				assert.same(settled, Points(), key)
				view:HideNow()
			end
		end)

		it("hides in the same call, and the next open takes clicks", function()
			ns.Options.db.instant = true
			view:Show()
			view:Hide()
			assert.is_false(view.frame:IsOwnShown())
			assert.same({}, FakeUI.bindings)
			view:Show()
			assert.is_true(view:IsShown())
			assert.is_true(view.rows[1]:IsMouseEnabled())
		end)

		it("does nothing on Hide while closed", function()
			ns.Options.db.instant = true
			view:Show()
			view:Hide()
			view:Hide()
			assert.is_false(view.frame:IsOwnShown())
		end)

		it("stays open when switched on during a fade-out", function()
			view:Show()
			view:Hide()
			ns.Options.db.instant = true
			view:Show()
			FakeUI.SetTime(1)
			FakeUI.Update()
			assert.is_true(view.frame:IsOwnShown())
			assert.equals(1, view.frame:GetAlpha())
			assert.is_true(view.rows[1]:IsMouseEnabled())
		end)
	end)

	it("says so when the bags have nothing in the category", function()
		view:Render({}, FOOD)
		assert.equals("No Food & Drink", view.empty:GetText())
		assert.is_true(view.empty:IsOwnShown())
	end)

	describe("after a use, as After using an item says", function()
		local BUFF = { itemID = 9, count = 1, name = "Elixir", icon = 1, kind = "elixir", group = "Elixirs", buff = true }
		-- Per value of the option: whether the list stays open after food, and after a buff item.
		local STAYS = { close = { food = false, buff = false }, buffs = { food = false, buff = true },
			open = { food = true, buff = true } }

		before_each(function() view:Render({ ENTRIES[1], ENTRIES[2], BUFF }, FOOD) end)

		local function Open(afterUse)
			ns.Options.db.afterUse = afterUse
			view:Show()
		end

		-- Whether a left-click on the row of `entry` leaves the list open.
		local function StaysOpen(afterUse, entry)
			used = 0
			Open(afterUse)
			if entry.buff then view:SetTab(ns.Groups.BUFFS.key) end
			for i = 1, view.used do
				if view.rows[i].entry == entry then FakeUI.Click(view.rows[i]) end
			end
			local open = used == 0 and view:IsShown()
			view:HideNow()
			return open
		end

		it("closes or stays open by the item used, on whatever tab", function()
			for afterUse in pairs(ns.Options.CHOICES.afterUse) do
				assert.equals(STAYS[afterUse].food, StaysOpen(afterUse, ENTRIES[1]), afterUse .. ", food")
				assert.equals(STAYS[afterUse].buff, StaysOpen(afterUse, BUFF), afterUse .. ", buff item")
			end
		end)

		it("kept open, takes clicks and keys as before: a second click uses again", function()
			Open("open")
			FakeUI.Click(view.rows[1])
			FakeUI.Click(view.rows[1])
			assert.equals(0, used)
			assert.is_true(view.rows[1]:IsMouseEnabled())
			FakeUI.Click(_G[FakeUI.bindings["2"]])
			local item = "item:" .. ENTRIES[1].itemID
			assert.same({ { item = item }, { item = item }, { item = "item:" .. ENTRIES[2].itemID } }, FakeUI.uses)
			assert.equals(0, used)
		end)

		it("kept open in slide mode, uses the lit row on each click anywhere", function()
			ns.Options.db.selectMode = "slide"
			Open("open")
			FakeUI.Click(view.pick)
			FakeUI.Click(view.pick)
			assert.equals(2, #FakeUI.uses)
			assert.equals(0, used)
			assert.is_true(view.pick:IsMouseEnabled())
		end)

		it("kept open in press mode, still closes on a right-click on a row, Escape and a click outside", function()
			ns.Options.db.keyMode = "press"
			view.watchClicks = true
			Open("open")
			FakeUI.Click(view.rows[1])
			assert.equals(0, used)
			FakeUI.Click(view.rows[1], "RightButton")
			assert.equals(1, used)
			FakeUI.Run(_G[FakeUI.bindings.ESCAPE], "OnClick")
			assert.equals(2, used)
			view.frame.mouseOver = false
			FakeUI.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
			assert.equals(3, used)
			assert.equals(1, #FakeUI.uses)
		end)

		it("kept open in press mode without the mouse-press event, still closes on a click outside the rows", function()
			ns.Options.db.keyMode = "press"
			view.watchClicks = false
			Open("open")
			FakeUI.Click(view.rows[1])
			assert.equals(0, used)
			FakeUI.Click(view.pick)
			assert.equals(1, used)
			assert.equals(1, #FakeUI.uses)
		end)
	end)
end)
