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
