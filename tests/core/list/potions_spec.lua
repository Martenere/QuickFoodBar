local Addon = require("tests.helpers.addon")

describe("Potions", function()
	local ns = Addon.Load(Addon.WithEffects({ "Potions" }))
	local Potions = ns.Potions

	local function Item(itemID, text)
		return { itemID = itemID, effect = ns.Effect.Parse(text) }
	end

	local function IDs(items)
		local ids = {}
		for i, item in ipairs(items) do ids[i] = item.itemID end
		return ids
	end

	describe("Kind", function()
		it("tells a healing potion from a mana potion by what it restores at once", function()
			assert.equals("heal", Potions.Kind(ns.Effect.Parse("Restores 70 to 90 health. (2 Min Cooldown)")))
			assert.equals("mana", Potions.Kind(ns.Effect.Parse("Restores 140 to 180 mana. (2 Min Cooldown)")))
			assert.equals("both", Potions.Kind(ns.Effect.Parse("Restores 90 to 150 mana and health.")))
		end)

		it("gives no kind to food, drink, other effects and unknown texts", function()
			assert.is_nil(Potions.Kind(ns.Effect.Parse("Restores 61.2 health over 18 sec.  Must remain seated while eating.")))
			assert.is_nil(Potions.Kind(ns.Effect.Parse("Restores 436.8 mana over 21 sec.  Must remain seated while drinking.")))
			assert.is_nil(Potions.Kind(ns.Effect.Parse("Increases run speed by 50% for 15 sec.")))
			assert.is_nil(Potions.Kind(nil))
		end)
	end)

	describe("Plan", function()
		it("lists each kind strongest first, whatever the order in the bags", function()
			local plan = Potions.Plan({
				Item(1, "Restores 70 to 90 health."),
				Item(2, "Restores 140 to 180 mana."),
				Item(3, "Restores 1050 to 1750 health."),
				Item(4, "Increases run speed by 50% for 15 sec."),
				Item(5, "Restores 1350 to 2250 mana."),
			})
			assert.same({ 3, 1 }, IDs(plan.heal))
			assert.same({ 5, 2 }, IDs(plan.mana))
		end)

		it("puts an item that restores both in both lists", function()
			local plan = Potions.Plan({ Item(1, "Restores 70 to 90 health."), Item(2, "Restores 90 to 150 mana and health.") })
			assert.same({ 2, 1 }, IDs(plan.heal))
			assert.same({ 2 }, IDs(plan.mana))
		end)

		it("has an empty list for every kind without potions", function()
			local plan = Potions.Plan({})
			for _, kind in ipairs(Potions.KINDS) do assert.same({}, plan[kind]) end
		end)
	end)

	describe("Macro", function()
		it("uses the items in order, one line each", function()
			local lines = {}
			for line in Potions.Macro({ { itemID = 13446 }, { itemID = 3928 } }):gmatch("[^\n]+") do lines[#lines + 1] = line end
			assert.same({ "/use item:13446", "/use item:3928" }, lines)
		end)

		it("is empty without items", function()
			assert.equals("", Potions.Macro({}))
		end)

		it("leaves out the items that do not fit, weakest first", function()
			local items = {}
			for i = 1, 60 do items[i] = { itemID = 10000 + i } end
			local text = Potions.Macro(items)
			assert.is_true(#text <= Potions.MACRO_LIMIT)
			assert.truthy(text:find("item:10001", 1, true))
			assert.is_nil(text:find("item:10060", 1, true))
			local short = Potions.Macro(items, 40)
			assert.is_true(#short <= 40 and #short > 0)
		end)
	end)
end)
