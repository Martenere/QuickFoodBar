local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")
local FakeUI = require("tests.helpers.fakeui")

-- What the open list costs, through the whole addon: the client's events in, bag scans and tooltip
-- reads out. The timer here runs C_Timer.After(0) callbacks only when the test ends a frame, as the
-- client does.
local SWORD = { name = "Sword", icon = 105, classID = 2, subClassID = 7, uncached = true }

describe("cost of the open list", function()
	local ns, queue, scans, reads, timers

	local function Install(world)
		FakeWoW.Install(world)
		scans, reads = 0, 0
		local numSlots, tooltip = C_Container.GetContainerNumSlots, C_TooltipInfo.GetItemByID
		C_Container.GetContainerNumSlots = function(bag)
			if bag == 0 then scans = scans + 1 end
			return numSlots(bag)
		end
		C_TooltipInfo.GetItemByID = function(id)
			reads = reads + 1
			return tooltip(id)
		end
	end

	local function EndFrame()
		local now = queue
		queue = {}
		for _, fn in ipairs(now) do fn() end
	end

	local function Bag(...)
		local bag = { size = 16 }
		for i, id in ipairs({ ... }) do bag[i] = { itemID = id, count = 1 } end
		return { [0] = bag }
	end

	local function Copy(item, changes)
		local out = {}
		for k, v in pairs(item) do out[k] = v end
		for k, v in pairs(changes or {}) do out[k] = v end
		return out
	end

	before_each(function()
		FakeUI.Install()
		Install({ items = { [1] = FakeWoW.BREAD }, bags = Bag(1) })
		Settings = {
			VarType = { Boolean = "Boolean" },
			RegisterVerticalLayoutCategory = function() return {}, { AddInitializer = function() end } end,
			RegisterAddOnSetting = function() return {} end,
			CreateCheckbox = function() end,
			RegisterAddOnCategory = function() end,
		}
		CreateSettingsButtonInitializer = function() return {} end
		GetBindingKey = function() return "F" end
		GetMacroIndexByName = function() return 0 end
		QuickFoodBarDB = nil
		ns = Addon.Load(Addon.LoadFiles())
		FakeUI.Fire("PLAYER_LOGIN")
		queue, timers = {}, {}
		C_Timer.After = function(seconds, fn)
			timers[#timers + 1] = seconds
			if seconds == 0 then queue[#queue + 1] = fn else fn() end
		end
	end)

	after_each(function()
		FakeUI.Uninstall()
		FakeWoW.Uninstall()
		Settings, CreateSettingsButtonInitializer, QuickFoodBarDB = nil, nil, nil
		GetBindingKey, GetMacroIndexByName, SettingsPanel, QuickFoodBarWelcome = nil, nil, nil, nil
	end)

	local function Open()
		QuickFoodBar_OnBinding("down")
		EndFrame()
	end

	local function Burst(id, n)
		for _ = 1, n do FakeUI.Fire("GET_ITEM_INFO_RECEIVED", id, true) end
	end

	it("does not redraw for item data of items it does not wait for", function()
		Install({ items = { [1] = Copy(FakeWoW.BREAD, { uncached = true }) }, bags = Bag(1) })
		Open()
		scans = 0
		for id = 100, 400 do FakeUI.Fire("GET_ITEM_INFO_RECEIVED", id, true) end
		EndFrame()
		assert.equals(0, scans)
	end)

	it("redraws once on the next frame for a burst of data of an item it waits for", function()
		local bread = Copy(FakeWoW.BREAD, { uncached = true })
		Install({ items = { [1] = bread }, bags = Bag(1) })
		Open()
		scans = 0
		bread.uncached = nil
		Burst(1, 300)
		assert.equals(0, scans)
		EndFrame()
		assert.equals(1, scans)
		assert.equals("Bread", ns.App.view.rows[1].Name:GetText())
		Burst(1, 300) -- the item is loaded now: nothing to wait for
		EndFrame()
		assert.equals(1, scans)
	end)

	it("listens to item data and bag changes only while the list is open", function()
		local function Listening(event)
			for _, frame in ipairs(FakeUI.frames) do
				if frame.events and frame.events[event] then return true end
			end
			return false
		end
		for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "BAG_UPDATE_DELAYED" }) do
			assert.is_false(Listening(event), event .. " before the first open")
			Open()
			assert.is_true(Listening(event), event .. " while open")
			ns.App.view:HideNow()
			assert.is_false(Listening(event), event .. " after close")
		end
	end)

	it("stops waiting for an item without a Use text after a few tries", function()
		local plain = Copy(FakeWoW.BREAD)
		plain.effect = nil
		Install({ items = { [1] = plain }, bags = Bag(1) })
		Open()
		scans = 0
		for _ = 1, 20 do
			Burst(1, 1)
			EndFrame()
		end
		assert.is_false(ns.App.waiting)
		assert.truthy(scans < 20, scans .. " redraws for an item that never gets a Use text")
		assert.equals("Bread", ns.App.view.rows[1].Name:GetText())
	end)

	it("still waits for a Use text that loads after the item", function()
		local bread = Copy(FakeWoW.BREAD, { effectLoading = true })
		Install({ items = { [1] = bread }, bags = Bag(1) })
		Open()
		assert.is_nil(ns.App.view.rows[1].entry.detail)
		bread.effectLoading = nil
		Burst(1, 1)
		EndFrame()
		assert.truthy(ns.App.view.rows[1].entry.detail)
	end)

	it("asks the client to load only food and drink from the bags", function()
		Install({ items = { [1] = Copy(FakeWoW.BREAD, { uncached = true }), [2] = SWORD }, bags = Bag(1, 2) })
		Open()
		assert.same({ 1 }, FakeWoW.requested)
	end)

	it("reads each item's tooltip once, not on every open", function()
		Install({ items = { [1] = FakeWoW.BREAD, [2] = FakeWoW.WATER }, bags = Bag(1, 2) })
		Open()
		assert.truthy(reads > 0)
		ns.App.view:HideNow()
		reads = 0
		Open()
		assert.equals(0, reads)
	end)

	it("reads a partly loaded Use text again, and shows it once whole", function()
		local filet = Copy(FakeWoW.BREAD, { effect = "Restores 2,451 health over 30 sec.  Must remain seated while eating. " })
		Install({ items = { [1] = filet }, bags = Bag(1) })
		Open()
		assert.is_nil(ns.App.view.rows[1].entry.detail)
		ns.App.view:HideNow()
		filet.effect = FakeWoW.BREAD.effect
		Open()
		assert.equals(ns.Effect.Short(ns.Effect.Parse(FakeWoW.BREAD.effect)), ns.App.view.rows[1].entry.detail)
	end)

	describe("with buff items in the bags", function()
		local Buffs = require("tests.helpers.buffs")
		local items, ids, list

		before_each(function()
			items, ids = Buffs.Items(ns)
			list = {}
			for _, id in pairs(ids) do list[#list + 1] = id end
			table.sort(list)
		end)

		local function Requested()
			local out = {}
			for _, id in ipairs(FakeWoW.requested) do out[#out + 1] = id end
			table.sort(out)
			return out
		end

		it("reads no tooltip for them, on the first open and on later ones", function()
			Install({ items = items, bags = Bag(unpack(list)) })
			Open()
			assert.equals(#list, #ns.App.view.entries)
			assert.equals(0, reads)
			ns.App.view:HideNow()
			Open()
			assert.equals(0, reads)
		end)

		it("redraws once on the next frame for a burst of data of one it waits for", function()
			local id = list[1]
			items[id].uncached = true
			Install({ items = items, bags = Bag(id) })
			Open()
			scans = 0
			items[id].uncached = nil
			Burst(id, 300)
			assert.equals(0, scans)
			EndFrame()
			assert.equals(1, scans)
			Burst(id, 300)
			EndFrame()
			assert.equals(1, scans)
		end)

		it("asks the client to load them, and still no item the list does not show", function()
			for _, id in pairs(ids) do items[id].uncached = true end
			items[1], items[2] = Copy(FakeWoW.BREAD, { uncached = true }), SWORD
			Install({ items = items, bags = Bag(1, 2, unpack(list)) })
			Open()
			local expected = { 1, unpack(list) }
			table.sort(expected)
			assert.same(expected, Requested())
		end)

		it("with the option off, asks the client to load what it asks for without them", function()
			for _, id in pairs(ids) do items[id].uncached = true end
			items[1], items[2] = Copy(FakeWoW.BREAD, { uncached = true }), SWORD
			ns.Options.db.buffItems = false
			Install({ items = items, bags = Bag(1, 2) })
			Open()
			local without = Requested()
			ns.App.view:HideNow()
			Install({ items = items, bags = Bag(1, 2, unpack(list)) })
			Open()
			assert.same(without, Requested())
			assert.equals(0, #ns.Groups.Filter(ns.App.view.entries, ns.Groups.BUFFS.key))
		end)

		it("in slide mode, sets the lit row's tooltip once, not on every frame", function()
			ns.Options.db.selectMode = "slide"
			Install({ items = items, bags = Bag(unpack(list)) })
			Open()
			ns.App.view:SetTab(ns.Groups.BUFFS.key)
			local tooltip = ns.App.view.tooltip
			assert.equals(ns.App.view.rows[1].entry.itemID, tooltip.item)
			assert.is_true(ns.App.view.rows[1].entry.buff)
			local sets = tooltip.itemSets
			for _ = 1, 5 do FakeUI.Update() end
			assert.equals(sets, tooltip.itemSets)
		end)
	end)

	it("starts the first-use timer only until the first-use check has run", function()
		FakeUI.Fire("PLAYER_ENTERING_WORLD")
		FakeUI.Fire("PLAYER_ENTERING_WORLD")
		local long = 0
		for _, seconds in ipairs(timers) do
			if seconds > 0 then long = long + 1 end
		end
		assert.equals(1, long)
	end)

	it("listens to key and macro changes only while the first-use window is open", function()
		local function Listening()
			return ns.events:IsEventRegistered("UPDATE_BINDINGS") and ns.events:IsEventRegistered("UPDATE_MACROS")
		end
		assert.is_false(Listening())
		GetBindingKey = function() return nil end
		FakeUI.Fire("PLAYER_ENTERING_WORLD")
		assert.is_true(QuickFoodBarWelcome:IsOwnShown())
		assert.is_true(Listening())
		FakeUI.Run(QuickFoodBarWelcome.Okay, "OnClick")
		assert.is_false(Listening())
	end)

	describe("when the player's auras or weapon effects change", function()
		-- The client's events, each with its arguments for the player's own character.
		local CHANGES = { { "UNIT_AURA", "player" }, { "WEAPON_ENCHANT_CHANGED" } }

		it("redraws the open list once on the next frame, however many changes came in this one", function()
			for _, change in ipairs(CHANGES) do
				Open()
				scans = 0
				for _ = 1, 5 do FakeUI.Fire(unpack(change)) end
				assert.equals(0, scans, change[1])
				EndFrame()
				assert.equals(1, scans, change[1])
				EndFrame()
				assert.equals(1, scans, change[1])
				ns.App.view:HideNow()
			end
		end)

		it("does not redraw for the auras of another unit", function()
			Open()
			scans = 0
			for _, unit in ipairs({ "target", "party1", "pet" }) do FakeUI.Fire("UNIT_AURA", unit) end
			EndFrame()
			assert.equals(0, scans)
		end)

		it("keeps waiting for a Use text that is still loading, however many changes come first", function()
			local bread = Copy(FakeWoW.BREAD, { effectLoading = true })
			Install({ items = { [1] = bread }, bags = Bag(1) })
			Open()
			for _ = 1, 4 * ns.App.MAX_TRIES do
				for _, change in ipairs(CHANGES) do FakeUI.Fire(unpack(change)) end
				EndFrame()
			end
			bread.effectLoading = nil
			Burst(1, 1)
			EndFrame()
			assert.truthy(ns.App.view.rows[1].entry.detail)
		end)

		it("marks a buff item active when its aura comes after the bag change of its use", function()
			local Buffs = require("tests.helpers.buffs")
			local items, ids = Buffs.Items(ns)
			local id
			for _, category in ipairs(Buffs.Categories(ns)) do
				if not (category.onWeapon or category.cooldown) then id = id or ids[category.key] end
			end
			items[id].spell = 7000
			local world = { items = items, bags = Bag(id) }
			Install(world)
			Open()
			local function Active()
				for _, entry in ipairs(ns.App.view.entries) do
					if entry.itemID == id then return entry.active end
				end
			end
			FakeUI.Fire("BAG_UPDATE_DELAYED")
			EndFrame()
			assert.is_nil(Active())
			world.auras = { [items[id].spell] = true }
			FakeUI.Fire("UNIT_AURA", "player")
			EndFrame()
			assert.is_true(Active())
		end)
	end)

	it("listens to every event of the list only while the list is open", function()
		assert.truthy(#ns.LIST_EVENTS > 0)
		local function Listening(event)
			for _, frame in ipairs(FakeUI.frames) do
				if frame.events and frame.events[event] then return true end
			end
			return false
		end
		for _, event in ipairs(ns.LIST_EVENTS) do assert.is_false(Listening(event), event .. " before the first open") end
		Open()
		for _, event in ipairs(ns.LIST_EVENTS) do assert.is_true(Listening(event), event .. " while open") end
		ns.App.view:HideNow()
		for _, event in ipairs(ns.LIST_EVENTS) do assert.is_false(Listening(event), event .. " after close") end
	end)
end)
