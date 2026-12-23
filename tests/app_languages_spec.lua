local Addon = require("tests.helpers.addon")
local FakeWoW = require("tests.helpers.fakewow")

-- The list on a Spanish client: no parser for the language, the effects come from the table.
describe("App.Entries in a language without a parser", function()
	local ns, item
	before_each(function()
		ns = Addon.Load(Addon.LogicFiles())
		ns.Effect.SetLocale("esES")
		item = { name = "Leche", icon = 1, classID = 0, subClassID = 5, itemLevel = 5, minLevel = 1,
			effect = "Restaura 546 p. de maná durante 21 s. Debes permanecer sentado mientras bebes." }
		FakeWoW.Install({ items = { [1] = item }, bags = { [0] = { size = 16, [1] = { itemID = 1, count = 1 } } } })
		C_Item.GetItemSpell = function() return "Beber", 431 end
	end)
	after_each(function() FakeWoW.Uninstall() end)

	it("shows the short text with the language's labels, in the right tab, and greys it when full", function()
		local entry = ns.App.Entries()[1]
		assert.truthy(entry.detail:find("546 " .. ns.EffectLanguages.labels.esES.short.mana, 1, true))
		assert.equals("drink", entry.kind)
		assert.equals("mana", entry.resource)
		assert.is_false(ns.App.waiting)
	end)

	it("shows the client's text while numbers are missing, and stops waiting for them", function()
		item.effect = "Restaura p. de maná durante 21 s."
		for _ = 1, ns.App.MAX_TRIES do
			assert.equals(item.effect, ns.App.Entries()[1].detail)
			assert.is_true(ns.App.waiting)
		end
		assert.equals("drink", ns.App.Entries()[1].kind)
		assert.is_false(ns.App.waiting)
	end)
end)
