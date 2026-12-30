-- Use cases: open, close and refresh the wheel. No WoW API; the view is passed in.
--
-- View: { Render(entries, category), Show(), Hide(), HideNow(), IsShown(): boolean }
-- The view's rows are secure buttons: a left-click uses the item. They cannot change in combat, so
-- the list never opens in combat (food cannot be eaten in combat anyway).
local _, ns = ...

local App = {}
ns.App = App

App.category = ns.Categories.FOOD

-- onBlocked (optional): called when the list cannot open because of combat.
-- later (optional): later(fn) runs fn once on the next frame. With it, many refresh reasons in one
-- frame while the list is open (a burst of item data) make one refresh; without it each runs at once.
function App.Init(view, onBlocked, later)
	App.view, App.onBlocked, App.later = view, onBlocked, later
end

-- How many refreshes in one open may find an item's Use text missing before the list stops
-- waiting for it: some food has no Use text at all, and the list must not wait for it forever.
App.MAX_TRIES = 3

-- itemID -> true for each item whose data the list still waits for. App.waiting: any.
App.waitingFor = {}
-- itemID -> refreshes in this open that found its Use text missing.
local tries = {}
-- itemID -> its Use text, once read whole.
local texts = {}

local function Wait(itemID)
	App.waitingFor[itemID] = true
	App.waiting = true
end

local function InCategory(slot)
	return ns.Categories.Matches(App.category, slot)
end

-- The slot's buff category (elixirs, scrolls, ...), or nil: food stays food, Options "buffItems" off
-- leaves every buff category out, and a category's own option off leaves that one out.
local function BuffCategory(slot)
	if InCategory(slot) or not ns.Options.Get("buffItems") then return nil end
	local category = ns.Categories.Of(slot)
	if not (category and category.buff) or ns.Options.Get(category.option) == false then return nil end
	return category
end

-- The entry's effect is there already, so using the item now would waste it: every weapon it can go on
-- carries a stone or an oil, its cooldown runs, or the player has the buff of this very item.
local function Active(entry, category)
	if category.onWeapon then
		for _, weapon in ipairs(entry.weapons) do
			if not weapon.enchanted then return false end
		end
		return #entry.weapons > 0
	end
	if category.cooldown then return ns.Items.OnCooldown(entry.itemID) end
	return ns.Player.HasBuff(ns.Items.SpellID(entry.itemID))
end

-- Buff entries { itemID, count, name, icon, quality, itemLevel, kind, group, buff = true, weapons (see
-- Player.Weapons; only for items that go on a weapon), active (true or absent, see Active), closesOnUse
-- (true or absent, see Categories), dimWhenFull (the option) }, per category, highest item level first. An unusable item is left out, once loaded.
local function BuffEntries(slots)
	local byCategory = {}
	for _, slot in ipairs(slots) do
		local category = BuffCategory(slot)
		if category then
			byCategory[category] = byCategory[category] or {}
			table.insert(byCategory[category], slot)
		end
	end
	local entries, weapons, dim = {}, nil, ns.Options.Get("dimWhenFull")
	for _, category in ipairs(ns.Categories.list) do
		for _, entry in ipairs(byCategory[category] and ns.Inventory.Collect(byCategory[category], category) or {}) do
			if entry.itemLevel == nil or ns.Items.CanUse(entry.itemID) then
				entry.kind, entry.buff, entry.group = category.key, true, category.label
				if category.onWeapon then
					weapons = weapons or ns.Player.Weapons()
					entry.weapons = weapons
				end
				entry.active = Active(entry, category) or nil
				entry.closesOnUse = category.closesOnUse
				entry.dimWhenFull = dim
				entries[#entries + 1] = entry
			end
		end
	end
	return entries
end

-- Usable items in the category, strongest first, with the fields of Effect.Fill (`detail` is only to
-- show); then the buff entries. Sets App.waiting while data may still arrive, and App.waitingFor to
-- the items it is for.
local function BagEntries()
	local function Listed(slot) return InCategory(slot) or BuffCategory(slot) ~= nil end
	local slots = ns.Bags.Scan(Listed)
	for _, slot in ipairs(slots) do
		if slot.itemLevel == nil and Listed(slot) then Wait(slot.itemID) end
	end
	return ns.Inventory.Collect(slots, App.category, ns.Player.Level()), BuffEntries(slots)
end

-- Debug option: how many samples one open shows, so the list does not fill the screen.
App.SAMPLES_MIN = 3
App.SAMPLES_MAX = 12
App.random = math.random

-- SAMPLES_MIN to SAMPLES_MAX samples, each picked at random, in EffectSamples order.
local function PickSamples()
	local all = ns.EffectSamples
	local order = {}
	for i = 1, #all do order[i] = i end
	local count = App.random(math.min(App.SAMPLES_MIN, #all), math.min(App.SAMPLES_MAX, #all))
	for i = 1, count do
		local j = App.random(i, #all)
		order[i], order[j] = order[j], order[i]
	end
	local picked = {}
	for i = 1, count do picked[i] = order[i] end
	table.sort(picked)
	local samples = {}
	for i, index in ipairs(picked) do samples[i] = all[index] end
	return samples
end

-- Debug option: the sample Use texts instead of the bags, each with its own text.
local function SampleEntries()
	local entries = {}
	for i, sample in ipairs(App.samples or ns.EffectSamples) do
		entries[i] = { itemID = sample.itemID, count = 1, name = sample.name, quality = 1,
			icon = ns.Items.Icon(sample.itemID), effectText = sample.text }
	end
	return entries
end

-- With the debug option debugEffectTexts: App.samples (or all of EffectSamples) instead of the bags.
-- sameData (optional): no item data can have arrived since the last call, so a Use text that is
-- still missing does not count as a try.
function App.Entries(sameData)
	local function Missed(id)
		if not sameData then tries[id] = (tries[id] or 0) + 1 end
		if (tries[id] or 0) <= App.MAX_TRIES then Wait(id) end
	end
	App.waiting, App.waitingFor = false, {}
	local entries, buffs
	if ns.Options.Get("debugEffectTexts") then entries = SampleEntries() else entries, buffs = BagEntries() end
	local full, dim = ns.Options.Get("fullEffectText"), ns.Options.Get("dimWhenFull")
	for _, entry in ipairs(entries) do
		local id = entry.itemID
		local text = entry.effectText or texts[id] or ns.Items.EffectText(id)
		local effect = ns.Effect.Read(text, not entry.effectText and ns.Items.SpellID(id) or nil)
		-- A partly loaded text would show half an effect, so show none and wait. A missing text may still
		-- be loading, or may not exist: wait only MAX_TRIES times. So too for a stale effect, which can
		-- show the client's own text meanwhile.
		local known = effect
		if effect and effect.partial and effect.stale then
			Missed(id)
		elseif effect and effect.partial then
			Wait(id)
			known = nil
		elseif effect == nil then
			Missed(id)
		elseif not entry.effectText then
			texts[id] = text
		end
		ns.Effect.Fill(entry, known, full)
		entry.kind = ns.Groups.Kind(effect)
		entry.dimWhenFull = dim -- the view greys name and icon while `resource` is full
	end
	for _, entry in ipairs(buffs or {}) do entries[#entries + 1] = entry end
	return entries
end

-- sameData: see App.Entries.
function App.Refresh(sameData)
	App.queued = false
	App.view:Render(App.Entries(sameData), App.category)
end

-- Refresh the open list: on the next frame when Init got `later`, so many calls in one frame make
-- one refresh. sameData: see App.Entries; it holds for the one refresh only when every call said so.
local newData = false
local function RefreshSoon(sameData)
	if not App.later then
		App.Refresh(sameData)
		return
	end
	newData = newData or not sameData
	if App.queued then return end
	App.queued = true
	App.later(function()
		local same = not newData
		newData = false
		if App.queued and App.view:IsShown() then App.Refresh(same) end
		App.queued = false
	end)
end

-- opts (optional): { anchor (see ActionBar.Anchor), press (stay open like Key behaviour Press once) }.
function App.Open(opts)
	if ns.Player.InCombat() then
		if App.onBlocked then App.onBlocked() end
		return
	end
	-- A new pick on each open only: a refresh while the list is open keeps the same samples.
	if ns.Options.Get("debugEffectTexts") then App.samples = PickSamples() end
	tries = {}
	App.Refresh()
	App.view:Show(opts)
end

-- The action bar button (macro "/qfb toggle"): open, or close. It always stays
-- open until closed, as with Key behaviour Press once: a slot cannot tell press from release.
function App.Toggle()
	if App.view:IsShown() then
		App.Close()
	else
		-- Without its button (an error in another addon's frame), the list still opens, by the cursor.
		local ok, anchor = pcall(ns.ActionBar.Anchor)
		App.Open({ anchor = ok and anchor or nil, press = true })
	end
end

function App.Close()
	App.view:Hide()
end

-- Key behaviour (Options "keyMode"): "hold" shows the list while the key is held; "press" opens it
-- on one press and closes it on the next.
function App.OnBinding(keystate)
	if ns.Options.Get("keyMode") == "press" then
		if keystate == "up" then return end
		if App.view:IsShown() then App.Close() else App.Open() end
	elseif keystate == "up" then
		App.Close()
	else
		App.Open()
	end
end

function App.OnBagsChanged()
	if App.view:IsShown() then RefreshSoon() end
end

-- The player's auras or weapon effects changed: an open list shows which buff items are active now.
function App.OnEffectsChanged()
	if App.view:IsShown() then RefreshSoon(true) end
end

-- Data of `itemID` arrived (GET_ITEM_INFO_RECEIVED). Refresh only an open list that waits for that
-- item: the client loads other items in bursts of hundreds (login, vendors, loot), and those must
-- not redraw the list. itemID nil: any item.
function App.OnItemDataLoaded(itemID)
	if not (App.waiting and App.view:IsShown()) then return end
	if itemID ~= nil and not App.waitingFor[itemID] then return end
	RefreshSoon()
end

-- Combat is about to start. Close at once: secure rows cannot be hidden in combat.
function App.OnCombatStart()
	App.view:HideNow()
end
