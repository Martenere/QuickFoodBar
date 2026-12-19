local Addon = require("tests.helpers.addon")

-- Labels in the client's language: Effect.SetLocale picks the parser and the labels together.
describe("effect labels per language", function()
	local ns, Languages, Format

	before_each(function()
		local files = {}
		for _, file in ipairs(Addon.LoadFiles()) do
			if file:match("^core/effect/") then files[#files + 1] = file end
		end
		ns = Addon.Load(files)
		Languages, Format = ns.EffectLanguages, ns.EffectFormat
	end)

	local BREAD = "Restores 72 health over 18 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 1 Stamina for 15 min."
	local BROT = "Stellt im Verlauf von 18 Sek. 72 Punkt(e) Gesundheit wieder her. Ihr müsst beim Essen sitzen bleiben. Wenn Ihr mindestens 10 Sek. mit Essen verbringt, werdet Ihr satt und erhaltet 15 Min. lang 1 Ausdauer."

	local function Short(text) return ns.Effect.Short(ns.Effect.Parse(text)) end

	local function Has(text, part) return text:find(part, 1, true) ~= nil end

	it("shows a language's own labels on its client", function()
		ns.Effect.SetLocale("deDE")
		local own = Languages.labels.deDE.short
		local text = Short(BROT)
		assert.is_true(Has(text, own.health))
		assert.is_true(Has(text, own.stamina))
		assert.is_false(Has(text, Format.LABELS.short.stamina))
	end)

	it("shows the reference label for a key a language leaves out", function()
		Languages.RegisterLabels("xxXX", { short = { stamina = "STAMx" } })
		ns.Effect.SetLocale("xxXX") -- no parsing pack: English texts are read
		local text = Short(BREAD)
		assert.is_true(Has(text, "STAMx"))
		assert.is_true(Has(text, Format.LABELS.short.health))
	end)

	it("shows the reference labels for a language without labels, and again after switching back", function()
		ns.Effect.SetLocale("noLabels")
		local reference = Short(BREAD)
		assert.is_true(Has(reference, Format.LABELS.short.stamina))
		ns.Effect.SetLocale("deDE")
		ns.Effect.SetLocale(Languages.DEFAULT)
		assert.equals(reference, Short(BREAD))
	end)

	it("uses only label keys the reference labels have", function()
		for locale, labels in pairs(Languages.labels) do
			for style, keys in pairs(labels) do
				assert(Format.LABELS[style], locale .. ": unknown label style " .. tostring(style))
				for key in pairs(keys) do
					assert(Format.LABELS[style][key] ~= nil, locale .. ": unknown " .. style .. " label " .. tostring(key))
				end
			end
		end
	end)
end)
