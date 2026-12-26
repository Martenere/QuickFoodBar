-- Harvest, for development: the Use text of every food and drink item, in the client's language, as
-- test data for the language packs (scripts/harvest.sh writes it to tests/fixtures/). Also the texts
-- of the items BuffRule judges, which scripts/harvest.sh enUS turns into core/list/BuffItems.lua.
--
-- "/qfb harvest" finds the items in the client's own item data (GetItemInfoInstant asks the server
-- nothing), then loads their tooltips and spells a few at a time (about 50 items a second, so the
-- server is never flooded) and asks for the reload that writes the result to disk. A reload before
-- the end keeps what is done: "/qfb harvest" again goes on from there and tries the missing items
-- again. "/qfb harvest restart" starts over for this language.
--
-- QuickFoodBarSelfTest.harvest[locale] = {
--   client = "1.60.1 build 71542", done = true once every item is in,
--   started = time() of the last "/qfb harvest" (scripts/harvest.sh --wait takes only a newer one),
--   items = { [itemID] = { name, use = Items.EffectText, spellID, spell = spell description } },
--   missing = { [itemID] = true } for items whose Use line never loaded (their spell text is kept),
--   other = { items, missing } the same two tables for the items BuffRule judges,
-- }
local _, ns = ...

local Harvest = {}
ns.Harvest = Harvest

Harvest.MAX_ID = 300000 -- the highest item ID looked at
Harvest.SCAN_STEP = 20000 -- item IDs looked at per frame while finding the items
Harvest.PER_TICK = 10 -- items asked for per tick
Harvest.TICK = 0.2 -- seconds between ticks
Harvest.TRIES = 15 -- ticks an item may take to load before it counts as missing

local running = false

local function Say(text)
	print(ns.TITLE .. " harvest: " .. text)
end

-- The harvest of the client's language in the saved variables.
local function Store(restart)
	local saved = ns.Diagnostics.Saved()
	local locale = GetLocale and GetLocale() or "enUS"
	saved.harvest = saved.harvest or {}
	if restart or not saved.harvest[locale] then
		local version, build = GetBuildInfo()
		saved.harvest[locale] = { client = tostring(version) .. " build " .. tostring(build), items = {}, missing = {} }
	end
	local store = saved.harvest[locale]
	store.other = store.other or { items = {}, missing = {} }
	store.done, store.started = nil, time and time() or nil
	return store, locale
end

-- Item IDs from the client's item data, then done(ids, others): food and drink, and the items
-- BuffRule judges. A slice per frame.
local function Scan(done)
	local food, ids, others, from = ns.Categories.FOOD, {}, {}, 1
	local function Step()
		local to = math.min(from + Harvest.SCAN_STEP - 1, Harvest.MAX_ID)
		for id = from, to do
			local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
			if classID == food.classID and subClassID == food.subClassID then
				ids[#ids + 1] = id
			elseif ns.BuffRule.Judges(classID, subClassID) then
				others[#others + 1] = id
			end
		end
		from = to + 1
		if from > Harvest.MAX_ID then return done(ids, others) end
		C_Timer.After(0, Step)
	end
	Step()
end

-- Load the items not yet in `store` ({ items, missing }), a few per tick, then done().
local function Load(store, ids, done)
	local queue, active, total, pos = {}, {}, 0, 1
	for _, id in ipairs(ids) do
		if not store.items[id] or store.missing[id] then queue[#queue + 1] = id end
	end
	total = #queue
	local reported = 0
	local function Tick()
		for _ = 1, Harvest.PER_TICK do
			local id = queue[pos]
			if not id then break end
			pos = pos + 1
			ns.Diagnostics.RequestItem(id)
			active[id] = 0
		end
		for id, tries in pairs(active) do
			local texts = ns.Diagnostics.ItemTexts(id)
			if texts or tries >= Harvest.TRIES then
				texts = texts or ns.Diagnostics.ItemTexts(id, true)
				store.items[id] = { name = texts.name, use = texts.use, spellID = texts.spellID, spell = texts.spell }
				store.missing[id] = not texts.complete or nil
				active[id] = nil
			else
				active[id] = tries + 1
			end
		end
		local finished = pos - 1
		for _ in pairs(active) do finished = finished - 1 end
		if total > 0 and finished * 4 >= (reported + 1) * total then
			reported = math.floor(finished * 4 / total)
			Say(finished .. " of " .. total .. " items.")
		end
		if queue[pos] or next(active) then
			C_Timer.After(Harvest.TICK, Tick)
		else
			done()
		end
	end
	Tick()
end

-- "/qfb harvest [restart]".
function Harvest.Start(restart)
	if running then
		Say("already running.")
		return
	end
	running = true
	local store, locale = Store(restart)
	Say("finding the food and drink items (" .. locale .. ")...")
	Scan(function(ids, others)
		Say(#ids .. " food and drink items; loading their texts...")
		Load(store, ids, function()
			Say(#others .. " other consumables; loading their texts...")
			Load(store.other, others, function()
				running = false
				store.done = true
				local count, missing = 0, 0
				for _ in pairs(store.items) do count = count + 1 end
				for _ in pairs(store.missing) do missing = missing + 1 end
				local kinds = { camp = 0, weapon = 0 }
				for _, item in pairs(store.other.items) do
					local kind = ns.BuffRule.Kind(item)
					if kind then kinds[kind] = kinds[kind] + 1 end
				end
				ns.Diagnostics.AskReload(ns.TITLE .. " harvest (" .. locale .. "): " .. count .. " items, "
					.. missing .. " without a Use line; " .. #others .. " other consumables, " .. kinds.camp
					.. " camp and " .. kinds.weapon .. " weapon items.")
			end)
		end)
	end)
end
