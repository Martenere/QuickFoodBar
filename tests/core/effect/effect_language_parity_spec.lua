local Addon = require("tests.helpers.addon")

-- Every language pack against the reference language, over the Use texts harvested from the real
-- client (/qfb harvest, scripts/harvest.sh -> tests/fixtures/effect_texts_<locale>.lua). The same
-- item must parse to the same effect in both languages: amounts, resources, stats, times, triggers.
-- Free text (skill and zone names, the alcohol's strength, the proc's action) is compared only for
-- being there. A language without a fixture is skipped.
describe("effect language parity", function()
	-- Items whose texts say different things in the two languages (the client's translation, not
	-- the parser): locale -> { [itemID] = reason }.
	local EXCEPTIONS = {
		deDE = {},
	}

	local ns
	before_each(function()
		-- The effect parser and every language pack, as Load.xml lists them.
		local files = {}
		for _, file in ipairs(Addon.LoadFiles()) do
			if file:match("^core/effect/") then files[#files + 1] = file end
		end
		ns = Addon.Load(files)
	end)
	after_each(function()
		ns.EffectParser.SetLocale(ns.EffectLanguages.DEFAULT)
	end)

	local function Fixture(locale)
		local file = io.open("tests/fixtures/effect_texts_" .. locale .. ".lua", "r")
		if not file then return nil end
		file:close()
		return dofile("tests/fixtures/effect_texts_" .. locale .. ".lua")
	end

	local function Texts(data)
		local out = {}
		for _, item in ipairs(data.items) do
			if item.text and item.text ~= "" then out[item.id] = item.text end
		end
		return out
	end

	local function Fields(t, keys)
		local parts = {}
		for _, key in ipairs(keys) do
			if t[key] ~= nil then parts[#parts + 1] = key .. "=" .. tostring(t[key]) end
		end
		return "{" .. table.concat(parts, " ") .. "}"
	end

	-- The language-neutral part of a parsed effect, as one comparable line.
	local function Neutral(effect)
		local parts = {}
		for _, restore in ipairs(effect.restores) do
			parts[#parts + 1] = "restore" .. Fields(restore, { "resource", "amount", "max", "percent", "timing", "seconds" })
		end
		for _, buff in ipairs(effect.buffs) do
			local fields = { stat = buff.stat, amount = buff.amount, max = buff.max, unit = buff.unit, sign = buff.sign,
				seconds = buff.seconds, trigger = buff.trigger, group = buff.group, permanent = buff.permanent,
				skill = buff.skill and true, zone = buff.zone and true }
			parts[#parts + 1] = "buff" .. Fields(fields, { "stat", "amount", "max", "unit", "sign", "seconds", "trigger",
				"group", "permanent", "skill", "zone" })
		end
		for _, proc in ipairs(effect.procs) do parts[#parts + 1] = "proc{seconds=" .. tostring(proc.seconds) .. "}" end
		if effect.xp then parts[#parts + 1] = "xp" .. Fields(effect.xp, { "percent", "seconds" }) end
		if effect.feast then parts[#parts + 1] = "feast" .. Fields(effect.feast, { "seconds", "players" }) end
		local flags = { seated = effect.seated, cooldown = effect.cooldown, drunk = effect.drunk,
			alcohol = effect.alcohol and true, usableIn = effect.usableIn and true, partial = effect.partial,
			other = #effect.other }
		parts[#parts + 1] = Fields(flags, { "seated", "cooldown", "drunk", "alcohol", "usableIn", "partial", "other" })
		return table.concat(parts, " ")
	end

	local function Parse(locale, text)
		ns.EffectParser.SetLocale(locale)
		return Neutral(ns.EffectParser.Parse(text))
	end

	it("parses every harvested item like the reference language", function()
		local reference = ns.EffectLanguages.DEFAULT
		local referenceData = Fixture(reference)
		if not referenceData then return end
		local referenceTexts = Texts(referenceData)
		for locale in pairs(ns.EffectLanguages.builders) do
			local data = locale ~= reference and Fixture(locale)
			if data then
				local exceptions = EXCEPTIONS[locale] or {}
				local wrong, compared = {}, 0
				for id, text in pairs(Texts(data)) do
					local expected = referenceTexts[id] and Parse(reference, referenceTexts[id])
					if expected then
						compared = compared + 1
						local got = Parse(locale, text)
						if exceptions[id] then
							if got == expected then wrong[#wrong + 1] = id .. ": listed as an exception but parses alike" end
						elseif got ~= expected then
							wrong[#wrong + 1] = id .. "\n  " .. reference .. ": " .. expected .. "\n  " .. locale .. ": " .. got
								.. "\n  text: " .. text
						end
					end
				end
				table.sort(wrong)
				assert(compared > 0, locale .. ": no item has a text in both languages")
				assert(#wrong == 0, locale .. ": " .. #wrong .. " of " .. compared .. " items differ:\n"
					.. table.concat(wrong, "\n"))
			end
		end
	end)
end)
