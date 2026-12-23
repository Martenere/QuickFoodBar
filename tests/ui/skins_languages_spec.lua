local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

-- Labels are only for the player to read. A display that takes meaning from them (a colour, a layout, a
-- greyed icon) looks different here: the labels say something else, at the same length.
describe("every style looks the same whatever the labels say", function()
	local ns, full
	before_each(function()
		FakeUI.Install()
		ns = Addon.Load(Addon.WithEffects({ "Options", "Chrome", "RowButton", "Skins", "Neutral", "Blizzlike",
			"Hypermodern", "EditModeAnchor" }))
		full = {}
		ns.Player = { FullColor = function(resource, normal, fullColor) return full[resource] and fullColor or normal end }

		local nonsense, swapped = {}, { short = {} }
		for style, labels in pairs(ns.EffectFormat.LABELS) do
			nonsense[style] = {}
			for key, label in pairs(labels) do nonsense[style][key] = label:gsub("%S", "x") end
		end
		local short = ns.EffectFormat.LABELS.short
		swapped.short.health, swapped.short.mana = short.mana, short.health
		ns.EffectLanguages.RegisterLabels("nonsense", nonsense)
		ns.EffectLanguages.RegisterLabels("swapped", swapped)
	end)
	after_each(function() FakeUI.Uninstall() end)

	local SKIP = { entry = true, parent = true, parts = true, points = true, V = true }

	-- Colours, visibility and size of the row and all in it, as text.
	local function Look(region, path, out, seen)
		if seen[region] then return end
		seen[region] = true
		if region.IsOwnShown then
			for _, field in ipairs({ "vertexColor", "textColor" }) do
				local c = region[field]
				if c then out[#out + 1] = path .. "." .. field .. "=" .. table.concat({ c[1], c[2], c[3] }, ",") end
			end
			out[#out + 1] = path .. " shown=" .. tostring(region:IsOwnShown()) .. " height=" .. tostring(region:GetHeight())
		end
		for key, value in pairs(region) do
			if type(value) == "table" and not SKIP[key] then Look(value, path .. "." .. tostring(key), out, seen) end
		end
	end

	local function Looks(skin, locale)
		ns.Effect.SetLocale(locale)
		local looks = {}
		local function Add(entry)
			local row = skin.NewRow(CreateFrame("Frame", nil, UIParent), nil,
				{ OnClick = function() end, OnEnter = function() end, OnLeave = function() end })
			entry.dimWhenFull = true
			row:SetEntry(entry, "1")
			row:Fit(skin.metrics.rowWidth)
			local out = {}
			Look(row, "row", out, {})
			table.sort(out)
			looks[#looks + 1] = entry.name .. "\n" .. table.concat(out, "\n")
		end
		for spellID in pairs(ns.EffectData) do
			local entry = { itemID = 1, name = "spell " .. spellID, icon = 1, count = 1, quality = 1 }
			ns.Effect.Fill(entry, ns.EffectLive.Known(spellID), false)
			Add(entry)
		end
		for _, entry in ipairs(ns.EditModeAnchor.Samples()) do Add(entry) end
		table.sort(looks)
		return looks
	end

	it("for every food and sample, with health and mana full or not", function()
		for _, isFull in ipairs({ false, true }) do
			full.health, full.mana, full.both = isFull, isFull, isFull
			for key, skin in pairs(ns.Skins.list) do
				local expected = Looks(skin, ns.EffectLanguages.DEFAULT)
				for _, locale in ipairs({ "nonsense", "swapped" }) do
					for i, look in ipairs(Looks(skin, locale)) do
						assert(look == expected[i], key .. " reads the labels (" .. locale .. "): " .. look:match("[^\n]*"))
					end
				end
			end
		end
	end)

	it("and the labels of every language fit the coloured chips", function()
		local skin = ns.Skins.Get("hypermodern")
		local row = skin.NewRow(CreateFrame("Frame", nil, UIParent), nil,
			{ OnClick = function() end, OnEnter = function() end, OnLeave = function() end })
		for locale in pairs(ns.EffectLanguages.labels) do
			ns.Effect.SetLocale(locale)
			for spellID, record in pairs(ns.EffectData) do
				local entry = { itemID = 1, name = "Food", icon = 1, count = 1 }
				ns.Effect.Fill(entry, ns.EffectLive.Known(spellID), false)
				row:SetEntry(entry, nil)
				-- A proc is a phrase, and something without a summary has no chips in any language.
				assert(row.parts or record.procs or not ns.Effect.Parts(entry.effect), locale .. ": " .. tostring(entry.detail))
			end
		end
	end)

	it("and the samples are in the player's language", function()
		for locale, labels in pairs(ns.EffectLanguages.labels) do
			ns.Effect.SetLocale(locale)
			local found = false
			for _, entry in ipairs(ns.EditModeAnchor.Samples()) do
				found = found or entry.detail:find(labels.short.health, 1, true) ~= nil
			end
			assert(found, locale)
		end
	end)
end)
