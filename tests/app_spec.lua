local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

describe("App.Entries", function()
	local ns

	before_each(function()
		ns = Addon.Load(Addon.LogicFiles())
	end)

	after_each(function() FakeWoW.Uninstall() end)

	local function Summary(text) return ns.Effect.Short(ns.Effect.Parse(text)) end

	it("marks entries whose effect gives a bonus", function()
		local feast = {
			name = "Feast", icon = 1, classID = 0, subClassID = 5, itemLevel = 45, minLevel = 1,
			effect = "Restores 874.8 health over 27 sec.  you will become well fed and gain 12 Stamina and Spirit for 15 min.",
		}
		FakeWoW.Install({
			items = { [1] = FakeWoW.BREAD, [2] = feast },
			bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 }, [2] = { itemID = 2, count = 1 } } },
		})
		local entries = ns.App.Entries()
		assert.equals("Feast", entries[1].name)
		assert.is_true(entries[1].bonus)
		assert.is_false(entries[2].bonus)
	end)

	it("names the resource that must be full for the item to be wasted", function()
		FakeWoW.Install({
			items = { [1] = FakeWoW.BREAD, [2] = FakeWoW.WATER },
			bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 }, [2] = { itemID = 2, count = 1 } } },
		})
		local entries = ns.App.Entries()
		assert.equals("mana", entries[1].resource)
		assert.equals("health", entries[2].resource)
	end)

	it("asks the view to grey wasted items unless the option is off", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD }, bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 } } } })
		assert.is_true(ns.App.Entries()[1].dimWhenFull)
		ns.Options.Init({ dimWhenFull = false })
		assert.is_false(ns.App.Entries()[1].dimWhenFull)
	end)

	it("waits for effect text that is still loading, and refreshes an open list when it arrives", function()
		local loading = {}
		for k, v in pairs(FakeWoW.BREAD) do loading[k] = v end
		loading.effectLoading = true
		local shown, rendered = true, nil
		ns.App.Init({ Render = function(_, entries) rendered = entries end, Show = function() end, IsShown = function() return shown end })
		FakeWoW.Install({ items = { [1] = loading }, bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 } } } })

		ns.App.Open()
		assert.is_true(ns.App.waiting)
		assert.is_nil(rendered[1].detail)

		loading.effectLoading = nil
		ns.App.OnItemDataLoaded()
		assert.equals(Summary(FakeWoW.BREAD.effect), rendered[1].detail)
		assert.is_false(ns.App.waiting)
	end)

	it("waits for effect text that is only partly loaded, and shows nothing of it until it is whole", function()
		local full = "Restores 2,451 health over 30 sec.  Must remain seated while eating. If you spend at least 10 sec eating you will become Well Fed and gain 25 Agility and 10 Stamina for 15 min."
		local item = { name = "Filet", icon = 1, classID = 0, subClassID = 5, itemLevel = 1, minLevel = 1,
			effect = "Restores 2,451 health over 30 sec.  Must remain seated while eating. " }
		local shown, rendered = true, nil
		ns.App.Init({ Render = function(_, entries) rendered = entries end, Show = function() end, IsShown = function() return shown end })
		FakeWoW.Install({ items = { [1] = item }, bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 } } } })

		ns.App.Open()
		assert.is_true(ns.App.waiting)
		assert.is_nil(rendered[1].detail)
		assert.is_false(rendered[1].bonus)
		assert.is_nil(rendered[1].resource)

		item.effect = full
		ns.App.OnItemDataLoaded()
		assert.is_false(ns.App.waiting)
		assert.equals(Summary(full), rendered[1].detail)
		assert.is_true(rendered[1].bonus)
	end)

	it("shows the sample effect texts instead of the bags when the debug option is on", function()
		FakeWoW.Install({ items = { [1] = FakeWoW.BREAD }, bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 } } } })
		ns.Options.Init({ debugEffectTexts = true })
		local entries = ns.App.Entries()
		assert.equals(#ns.EffectSamples, #entries)
		assert.equals(ns.EffectSamples[1].name, entries[1].name)
		assert.equals(Summary(ns.EffectSamples[1].text), entries[1].detail)
		assert.equals("health", entries[1].resource)
		local byName = {}
		for _, entry in ipairs(entries) do byName[entry.name] = entry end
		assert.equals("drink", byName["Green Tea Leaf"].kind)
		assert.is_true(byName["Filet o' Flank"].bonus)
		assert.is_nil(byName["Filet o' Flank (loading)"].detail)
		assert.is_true(ns.App.waiting)

		ns.Options.Init({ debugEffectTexts = false })
		assert.same({ "Bread" }, { ns.App.Entries()[1].name, ns.App.Entries()[2] })
	end)
	it("shows a random few samples on each open, and keeps them while the list is open", function()
		local rendered
		ns.App.Init({ Render = function(_, entries) rendered = entries end, Show = function() end, IsShown = function() return true end })
		FakeWoW.Install({ items = {}, bags = { [0] = { size = 16 } } })
		ns.Options.Init({ debugEffectTexts = true })

		local picks = { 3, 5, 2, 9 } -- count 3, then swap in samples 5, 2 and 9
		ns.App.random = function(low) return table.remove(picks, 1) or low end
		ns.App.Open()
		assert.same({ ns.EffectSamples[2].name, ns.EffectSamples[5].name, ns.EffectSamples[9].name },
			{ rendered[1].name, rendered[2].name, rendered[3].name })
		assert.equals(3, #rendered)

		ns.App.OnItemDataLoaded()
		assert.equals(3, #rendered)

		ns.App.random = math.random
		for _ = 1, 50 do
			ns.App.Open()
			assert.is_true(#rendered >= ns.App.SAMPLES_MIN and #rendered <= ns.App.SAMPLES_MAX)
		end
	end)
end)

describe("App.Entries with buff items in the bags", function()
	local Buffs = require("tests.helpers.buffs")
	local ns, items, ids

	-- The bags hold bread, water and one item per buff category; `without` leaves the buff items out.
	local function Install(without, equipped)
		local bag = { size = 16, [1] = { itemID = 1, count = 2 }, [2] = { itemID = 2, count = 1 } }
		if not without then
			for _, id in pairs(ids) do bag[#bag + 1] = { itemID = id, count = 1 } end
		end
		FakeWoW.Install({ items = items, bags = { [0] = bag }, equipped = equipped })
	end

	local function Find(entries, itemID)
		for _, entry in ipairs(entries) do
			if entry.itemID == itemID then return entry end
		end
	end

	before_each(function()
		ns = Addon.Load(Addon.LogicFiles())
		items, ids = Buffs.Items(ns)
		items[1], items[2] = FakeWoW.BREAD, FakeWoW.WATER
		items[3], items[4], items[5] = FakeWoW.MACE, FakeWoW.DAGGER, FakeWoW.SHIELD
	end)

	after_each(function() FakeWoW.Uninstall() end)

	it("makes an entry of its category's kind for each, with no effect label", function()
		Install()
		local entries = ns.App.Entries()
		for key, id in pairs(ids) do
			local entry = Find(entries, id)
			assert.truthy(entry, key)
			assert.equals(key, entry.kind)
			assert.is_true(entry.buff)
			assert.is_nil(entry.detail)
			assert.equals(items[id].name, entry.name)
		end
	end)

	it("gives each its category's label as its group", function()
		Install()
		local entries = ns.App.Entries()
		for _, category in ipairs(Buffs.Categories(ns)) do
			assert.equals(category.label, Find(entries, ids[category.key]).group)
		end
		assert.is_nil(Find(entries, 1).group)
	end)

	it("puts the client's elixirs and flasks in one kind, scrolls in another, and leaves potions out", function()
		local bag = { size = 16 }
		for id, item in ipairs({ FakeWoW.ELIXIR, FakeWoW.FLASK, FakeWoW.SCROLL, FakeWoW.POTION }) do
			items[20 + id], bag[id] = item, { itemID = 20 + id, count = 1 }
		end
		FakeWoW.Install({ items = items, bags = { [0] = bag } })
		local entries = ns.App.Entries()
		local elixir, flask, scroll = Find(entries, 21), Find(entries, 22), Find(entries, 23)
		assert.is_true(elixir.buff and flask.buff and scroll.buff)
		assert.equals(elixir.kind, flask.kind)
		assert.is_true(elixir.kind ~= scroll.kind)
		assert.is_nil(Find(entries, 24))
	end)

	it("builds the food and drink entries as without them, and puts them first", function()
		Install(true)
		local food = ns.App.Entries()
		Install()
		local entries = ns.App.Entries()
		for i, entry in ipairs(food) do assert.same(entry, entries[i]) end
		assert.truthy(#entries > #food)
	end)

	it("leaves out an item the client says the character cannot use", function()
		for _, id in pairs(ids) do items[id].unusable = true end
		Install()
		for _, id in pairs(ids) do assert.is_nil(Find(ns.App.Entries(), id)) end
	end)

	it("shows an item whose data is not loaded and waits for it; it leaves when the client then says no", function()
		for _, id in pairs(ids) do items[id].uncached, items[id].unusable = true, true end
		Install()
		local entries = ns.App.Entries()
		for _, id in pairs(ids) do
			assert.truthy(Find(entries, id))
			assert.is_true(ns.App.waitingFor[id])
		end
		for _, id in pairs(ids) do items[id].uncached = nil end
		entries = ns.App.Entries()
		for _, id in pairs(ids) do assert.is_nil(Find(entries, id)) end
		assert.is_false(ns.App.waiting)
	end)

	it("gives an item that goes on a weapon the equipped weapons, and no other item", function()
		Install(false, { [16] = 3, [17] = 4 })
		local entries = ns.App.Entries()
		for _, category in ipairs(Buffs.Categories(ns)) do
			local weapons = Find(entries, ids[category.key]).weapons
			if category.onWeapon then
				assert.same({ 16, 17 }, { weapons[1].slot, weapons[2].slot })
				assert.equals(FakeWoW.MACE.name, weapons[1].name)
			else
				assert.is_nil(weapons)
			end
		end
		assert.is_nil(Find(entries, 1).weapons)
	end)

	it("with the option off, gives the entries of bags without them", function()
		Install(true)
		local food = ns.App.Entries()
		ns.Options.Init({ buffItems = false })
		Install()
		assert.same(food, ns.App.Entries())
	end)

	it("shows them by default", function()
		assert.is_true(ns.Options.DEFAULTS.buffItems)
	end)

	it("tells the view which entries always close the list on use: those of a category that says so", function()
		Install()
		local entries, closing = ns.App.Entries(), {}
		for _, category in ipairs(ns.Categories.list) do
			if category.closesOnUse then closing[category.key] = true end
		end
		assert.truthy(next(closing))
		for _, entry in ipairs(entries) do
			assert.equals(closing[entry.kind], entry.closesOnUse, entry.name)
		end
	end)

	it("with one kind's option off, leaves that kind out and keeps the others and the food", function()
		Install(true)
		local food = ns.App.Entries()
		for _, off in ipairs(Buffs.Categories(ns)) do
			ns.Options.Init({ [off.option] = false })
			Install()
			local entries = ns.App.Entries()
			for _, category in ipairs(Buffs.Categories(ns)) do
				assert.equals(category ~= off, Find(entries, ids[category.key]) ~= nil, off.key .. " off: " .. category.key)
			end
			for i, entry in ipairs(food) do assert.same(entry, entries[i]) end
		end
	end)

	it("with every kind's option off, gives the entries of the buff items option off", function()
		ns.Options.Init({ buffItems = false })
		Install()
		local masterOff = ns.App.Entries()
		local saved = {}
		for _, category in ipairs(Buffs.Categories(ns)) do saved[category.option] = false end
		ns.Options.Init(saved)
		assert.is_true(ns.Options.Get("buffItems"))
		assert.same(masterOff, ns.App.Entries())
	end)

	it("does not wait for an unloaded item of a kind whose option is off", function()
		for _, id in pairs(ids) do items[id].uncached = true end
		for _, off in ipairs(Buffs.Categories(ns)) do
			ns.Options.Init({ [off.option] = false })
			Install()
			ns.App.Entries()
			for _, category in ipairs(Buffs.Categories(ns)) do
				assert.equals(category ~= off, ns.App.waitingFor[ids[category.key]] == true, off.key .. " off: " .. category.key)
			end
		end
	end)
end)

describe("App.Entries and buff items whose effect is active", function()
	local Buffs = require("tests.helpers.buffs")
	local ns, items, ids, world
	local MACE, DAGGER, SPELL = 3, 4, 7000

	local function Find(entries, itemID)
		for _, entry in ipairs(entries) do
			if entry.itemID == itemID then return entry end
		end
	end

	-- Bread, water and one item per buff category in the bags; `world` holds the rest of the state.
	local function Entries()
		local bag = { size = 16, [1] = { itemID = 1, count = 2 }, [2] = { itemID = 2, count = 1 } }
		for _, id in pairs(ids) do bag[#bag + 1] = { itemID = id, count = 1 } end
		world.items, world.bags = items, { [0] = bag }
		FakeWoW.Install(world)
		return ns.App.Entries()
	end

	-- Makes the effect of the category's item active: its weapon carries an effect, its cooldown runs,
	-- or the player has the buff of its Use spell.
	local function Activate(category)
		local id = ids[category.key]
		if category.onWeapon then
			world.equipped, world.weaponEnchants = { [16] = MACE }, { [16] = true }
		elseif category.cooldown then
			world.cooldowns = world.cooldowns or {}
			world.cooldowns[id] = { 100, 3600 }
		else
			world.auras = world.auras or {}
			world.auras[items[id].spell] = true
		end
	end

	before_each(function()
		ns = Addon.Load(Addon.LogicFiles())
		items, ids = Buffs.Items(ns)
		for _, id in pairs(ids) do items[id].spell = SPELL + id end
		items[1], items[2], items[MACE], items[DAGGER] = FakeWoW.BREAD, FakeWoW.WATER, FakeWoW.MACE, FakeWoW.DAGGER
		world = {}
	end)

	after_each(function() FakeWoW.Uninstall() end)

	it("marks no entry at rest", function()
		for _, entry in ipairs(Entries()) do assert.is_nil(entry.active, entry.name) end
	end)

	it("marks the entry of each category while its effect is active, and no other", function()
		for _, category in ipairs(Buffs.Categories(ns)) do
			world = {}
			Activate(category)
			for _, entry in ipairs(Entries()) do
				assert.equals(entry.itemID == ids[category.key] or nil, entry.active, category.key .. ": " .. entry.name)
			end
		end
	end)

	it("does not mark an item without a Use spell, nor one whose buff is another item's", function()
		for _, category in ipairs(Buffs.Categories(ns)) do
			if not (category.onWeapon or category.cooldown) then
				local id = ids[category.key]
				world = { auras = { [items[id].spell + 1000] = true, [SPELL] = true } }
				assert.is_nil(Find(Entries(), id).active)
				world.auras[items[id].spell] = true
				items[id].spell = nil
				assert.is_nil(Find(Entries(), id).active)
			end
		end
	end)

	it("marks a weapon item only when every equipped weapon carries an effect", function()
		local function Active(equipped, enchants)
			world = { equipped = equipped, weaponEnchants = enchants }
			local entries, out = Entries(), nil
			for _, category in ipairs(Buffs.Categories(ns)) do
				if category.onWeapon then out = Find(entries, ids[category.key]).active end
			end
			return out
		end
		local both = { [16] = MACE, [17] = DAGGER }
		assert.is_true(Active({ [16] = MACE }, { [16] = true }))
		assert.is_nil(Active({ [16] = MACE }, {}))
		assert.is_true(Active(both, { [16] = true, [17] = true }))
		assert.is_nil(Active(both, { [16] = true }))
		assert.is_nil(Active(both, { [17] = true }))
		assert.is_nil(Active({}, { [16] = true, [17] = true }))
	end)

	it("does not mark a weapon item for a class effect on the weapon", function()
		world = { equipped = { [16] = MACE }, weaponImbues = { [16] = true } }
		for _, entry in ipairs(Entries()) do assert.is_nil(entry.active, entry.name) end
	end)

	it("asks the view to grey them unless the option is off, and marks them either way", function()
		for _, category in ipairs(Buffs.Categories(ns)) do Activate(category) end
		for _, dim in ipairs({ true, false }) do
			ns.Options.Init({ dimWhenFull = dim })
			local entries = Entries()
			for _, id in pairs(ids) do
				assert.equals(dim, Find(entries, id).dimWhenFull)
				assert.is_true(Find(entries, id).active)
			end
		end
	end)

	it("builds the food and drink entries the same whatever is active", function()
		local rest = Entries()
		for _, category in ipairs(Buffs.Categories(ns)) do Activate(category) end
		world.auras[SPELL] = true
		local entries = Entries()
		for _, id in ipairs({ 1, 2 }) do assert.same(Find(rest, id), Find(entries, id)) end
	end)

	it("still lists everything, with nothing marked, when the client's reads raise or are missing", function()
		local function Break(api)
			for _, category in ipairs(Buffs.Categories(ns)) do Activate(category) end
			local count = #Entries()
			C_UnitAuras.GetPlayerAuraBySpellID, C_Item.GetWeaponEnchantInfo, C_Item.GetItemCooldown = api, api, api
			local entries = ns.App.Entries()
			assert.equals(count, #entries)
			for _, entry in ipairs(entries) do assert.is_nil(entry.active, entry.name) end
		end
		Break(function() error("blocked") end)
		Break(nil)
	end)
end)
