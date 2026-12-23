local Addon = require("tests.helpers.addon")

-- The effect table with live numbers: how known food reads in any client language.
describe("effect table", function()
	local ns
	before_each(function()
		local files = {}
		for _, file in ipairs(Addon.LoadFiles()) do
			if file:match("^core/effect/") then files[#files + 1] = file end
		end
		ns = Addon.Load(files)
	end)

	local function Items(locale)
		local out = {}
		for _, item in ipairs(dofile("tests/fixtures/effect_texts_" .. locale .. ".lua").items) do
			if item.text and item.text ~= "" then out[#out + 1] = item end
		end
		return out
	end

	-- What the list takes from an effect.
	local function Shown(effect)
		return table.concat({ tostring(ns.Effect.Short(effect)), tostring(effect.seated),
			tostring(ns.Effect.HasBonus(effect)), tostring((ns.Effect.Resource(effect))) }, " | ")
	end

	local BREAD = { text = "Restores 294 health over 21 sec.  Must remain seated while eating.", spell = 434 }
	local PIE = 1248384 -- 294 health over 21 sec, 10 sec eating, 3 Strength for 15 min, 5% XP

	it("is what the harvested English texts give (run scripts/harvest.sh enUS, or effect_data.lua)", function()
		local f = io.open("QuickFoodBar/core/effect/EffectData.lua", "rb")
		local committed = f:read("*a")
		f:close()
		assert.is_true(committed == dofile("scripts/effect_data.lua").Generate(), "EffectData.lua is not up to date")
	end)

	-- German stands for every other language: real texts from a client, read without knowing a word.
	-- A harvest from another build may have other amounts: such an item may be stale, never wrong.
	it("shows every harvested item like the parser, in English and in German", function()
		local english, client = {}, dofile("tests\/fixtures\/effect_texts_enUS.lua").client
		for _, item in ipairs(Items("enUS")) do english[item.id] = item.text end
		local function Numbers(text)
			local numbers = ns.EffectLive.Numbers(text)
			table.sort(numbers)
			return table.concat(numbers, " ")
		end
		for _, locale in ipairs({ "enUS", "deDE" }) do
			ns.Effect.SetLocale(locale)
			local otherBuild = dofile("tests\/fixtures\/effect_texts_" .. locale .. ".lua").client ~= client
			for _, item in ipairs(Items(locale)) do
				local effect = ns.EffectLive.Read(item.text, item.spellID)
				local where = locale .. " " .. item.id .. " " .. item.name
				local rebalanced = otherBuild and english[item.id] and Numbers(item.text) ~= Numbers(english[item.id])
				assert(effect and (rebalanced or not effect.stale), where .. ": does not fit the table")
				if not effect.stale then
					assert.equals(where .. Shown(ns.Effect.Parse(item.text)), where .. Shown(effect))
				end
			end
		end
	end)

	-- Texts put together from the client's own data tables (templates and cooldown strings of build
	-- 71542) with English values; the thousands separator as the client may write it.
	it("reads Spanish, French, Russian, Korean and Chinese texts", function()
		local texts = {
			"Restaura 294 p. de salud durante 21 s. Debes permanecer sentado mientras comes. Si pasas al menos 10 s comiendo, quedarás bien alimentado y ganarás 3 p. de fuerza durante 15 min. Además, la experiencia obtenida al matar enemigos aumenta un 5%. (1 s de tiempo de reutilización).",
			"Rend 294 points de vie en 21 sec. Vous devez rester assis pendant que vous mangez. Si vous passez au moins 10 s à manger, vous obtiendrez l’effet Bien nourri et bénéficierez d’un bonus de 3 à la Force pendant 15 min. L’expérience que vous gagnez en éliminant des adversaires est également augmentée de 5\194\160%. (1 s de recharge.)",
			"Восполняет 294 ед. здоровья за 21 сек. По истечении 10 секунд персонаж насыщается, и его сила повышается на 3 на 15 мин. Кроме того, опыт за убийство увеличивается на 5%. (Восстановление: 1 сек)",
			"21초에 걸쳐 총 294의 생명력이 회복됩니다. 음식을 꾸준히 10초 이상 먹으면 포만감을 느끼게 되고 15분 동안 힘이 3만큼 증가합니다. 추가로, 적 처치 시 획득하는 경험치가 5%만큼 증가합니다. (1초 후 재사용 가능)",
			"在21秒内恢复总计294点生命值，进食时必须保持坐姿。如果你花费至少10秒钟进食，你就会获得进食充分的效果，使你的力量提高3点，持续15分钟。此外，击杀获得的经验值提高5%。 （1秒冷却）",
		}
		ns.Effect.SetLocale("xxXX")
		for _, text in ipairs(texts) do
			local effect = ns.Effect.Read(text, PIE)
			assert(not effect.stale, text)
			assert.equals(294, effect.restores[1].amount)
			assert.equals("strength", effect.buffs[1].stat)
			assert.equals(5, effect.xp.percent)
		end
	end)

	it("reads thousands however the client writes them", function()
		for _, number in ipairs({ "1,046", "1.046", "1 046", "1\194\160046", "1\226\128\175046", "1046" }) do
			local effect = ns.EffectLive.Read("Restaura " .. number .. " p. de maná durante 24 s.", 432)
			assert(not effect.stale and effect.restores[1].amount == 1046, number)
		end
	end)

	-- The rebalance of build 71309 raised most food by about 25% without changing a word.
	it("shows the text's own amount after a rebalance, or the text itself, never the old amount", function()
		ns.Effect.SetLocale("xxXX")
		local followed = 0
		for _, item in ipairs(Items("enUS")) do
			local record = ns.EffectData[item.spellID]
			local restore = record.restores and record.restores[1]
			local old = restore and restore.amount
			if old and old > 30 then
				local new = math.floor(old * 1.25)
				local text = item.text:gsub("%d[%d,]*", function(n)
					if tonumber((n:gsub(",", ""))) == old then return tostring(new) end
				end)
				local effect = ns.Effect.Read(text, item.spellID)
				if effect.stale then
					assert.equals(effect.text, ns.Effect.Describe(effect, false))
				else
					assert(effect.restores[1].amount == new, item.name)
					followed = followed + 1
				end
			end
		end
		assert.is_true(followed > 250)
	end)

	it("leaves XP out when the client does not show that sentence", function()
		ns.Effect.SetLocale("xxXX")
		local effect = ns.Effect.Read("Restores 294 health over 21 sec. If you spend at least 10 sec eating, gain 3 Strength for 15 min.", PIE)
		assert.is_nil(effect.xp)
		assert.is_nil(effect.stale)
		assert.equals(3, effect.buffs[1].amount)
	end)

	it("never takes a cooldown for the XP bonus when the client does not show that sentence", function()
		ns.Effect.SetLocale("xxXX")
		local text = "Restores 294 health over 21 sec, 10 sec eating, 3 Strength for 15 min."
		for _, cooldown in ipairs({ " (1 Sec Cooldown)", " (1 Sec Cooldown).", "（1秒冷却）", "（1秒冷却）。" }) do
			local effect = ns.Effect.Read(text .. cooldown, PIE)
			assert(not effect.stale and not effect.xp, cooldown)
		end
		local unknown = ns.Effect.Read(text .. " Cooldown: 1 sec.", PIE)
		assert.equals(unknown.text, ns.Effect.Describe(unknown, false))
	end)

	it("does not guess: two new amounts, a new time, or a new amount equal to another number", function()
		for _, text in ipairs({
			"Restores 368 health over 21 sec, 10 sec eating, 4 Strength for 15 min, 5%.",
			"Restores 294 health over 24 sec, 10 sec eating, 3 Strength for 15 min, 5%.",
			"Restores 294 health over 21 sec, 10 sec eating, 5 Strength for 15 min, 5%.",
			"Restores 294 health over 21 sec, 10 sec eating, 3 Strength and 3 Stamina for 15 min, 5%.",
		}) do
			assert(ns.EffectLive.Read(text, PIE).stale, text)
		end
	end)

	it("shows the client's text when the numbers do not fit, and keeps what the food restores", function()
		ns.Effect.SetLocale("xxXX")
		local text = "Restaura 300 p. de salud durante 30 s."
		local effect = ns.Effect.Read(text, BREAD.spell)
		assert.equals(text, ns.Effect.Describe(effect, false))
		assert.equals("health", ns.Effect.Resource(effect))
	end)

	it("follows the words, not the table, in a language with a pack", function()
		for locale, text in pairs({
			enUS = "Restores 294 mana over 21 sec.  Must remain seated while drinking.",
			deDE = "Stellt im Verlauf von 21 Sek. 294 Punkt(e) Mana wieder her. Ihr müsst beim Trinken sitzen bleiben.",
		}) do
			ns.Effect.SetLocale(locale)
			local effect = ns.Effect.Read(text, BREAD.spell) -- the numbers of BREAD, which gives health
			assert(ns.Effect.Resource(effect) == "mana", locale)
		end
	end)

	it("shows the client's text rather than an English phrase in a language without that name", function()
		local CHILI, text = 15852, "Texte du client, 10 min."
		ns.Effect.SetLocale("xxXX")
		local effect = ns.Effect.Read(text, CHILI)
		assert.equals(text, ns.Effect.Describe(effect, false))
		assert.is_nil(ns.Effect.Parts(effect))
		assert.is_true(ns.Effect.HasBonus(effect))
		for locale in pairs(ns.EffectLanguages.labels) do
			if not ns.EffectLanguages.builders[locale] then
				ns.Effect.SetLocale(locale)
				assert(ns.Effect.Describe(ns.Effect.Read(text, CHILI), false) ~= text, locale)
			end
		end
	end)

	it("shows the text of a spell the table does not have", function()
		ns.Effect.SetLocale("xxXX")
		local text = "Restaura 1 p. de salud."
		assert.equals(text, ns.Effect.Describe(ns.Effect.Read(text, 1), false))
		assert.is_nil(ns.Effect.Read(nil, 1))
	end)

	it("flags a text with holes or missing numbers as partly loaded", function()
		assert.truthy(ns.EffectLive.Read("Restores  health over 21 sec.", BREAD.spell).partial)
		assert.truthy(ns.EffectLive.Read("在21秒内恢复点生命值。", BREAD.spell).partial)
		assert.is_nil(ns.EffectLive.Read(BREAD.text, BREAD.spell).partial)
	end)

	it("picks among three plural forms", function()
		local forms = " |4секунда:секунды:секунд;"
		for n, word in pairs({ [1] = "секунда", [3] = "секунды", [5] = "секунд", [11] = "секунд", [12] = "секунд",
			[21] = "секунда", [22] = "секунды" }) do
			assert.equals(n .. " " .. word, ns.EffectLex.Expand(n .. forms))
		end
	end)

	it("has a label in every language file for all the table can show", function()
		local need = { short = { xp = true }, names = {} }
		for _, record in pairs(ns.EffectData) do
			for _, restore in ipairs(record.restores or {}) do need.short[restore.resource] = true end
			for _, buff in ipairs(record.buffs or {}) do
				need.short[buff.stat] = true
				if buff.skill then need.names[buff.skill] = true end
				if buff.zone then need.names[buff.zone] = true end
			end
			for _, proc in ipairs(record.procs or {}) do need.names[proc.action] = true end
		end
		for locale, labels in pairs(ns.EffectLanguages.labels) do
			for style, keys in pairs(need) do
				for key in pairs(keys) do assert(labels[style][key], locale .. ": no " .. style .. " label for " .. key) end
			end
			for key in pairs(ns.EffectFormat.LABELS.words) do assert(labels.words[key], locale .. ": no word " .. key) end
		end
	end)
end)
