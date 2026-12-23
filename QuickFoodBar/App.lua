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

-- Usable items in the category, strongest first, each with `detail` (its effect text, short or full)
-- `bonus` (the effect gives more than health or mana) and `resource` ("health", "mana" or "both":
-- what must be full for the item to be wasted; the view asks the client, as health can be secret).
-- App.waiting is true afterwards while some data may still arrive (item level, or effect text missing
-- or only partly loaded); App.waitingFor holds those items. With the debug option debugEffectTexts,
-- the entries are the sample texts of App.samples (all of EffectSamples until App.Open picks some)
-- instead of the bags.
local function BagEntries()
	local slots = ns.Bags.Scan(InCategory)
	for _, slot in ipairs(slots) do
		if slot.itemLevel == nil and InCategory(slot) then Wait(slot.itemID) end
	end
	return ns.Inventory.Collect(slots, App.category, ns.Player.Level())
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

function App.Entries()
	App.waiting, App.waitingFor = false, {}
	local entries = ns.Options.Get("debugEffectTexts") and SampleEntries() or BagEntries()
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
			tries[id] = (tries[id] or 0) + 1
			if tries[id] <= App.MAX_TRIES then Wait(id) end
		elseif effect and effect.partial then
			Wait(id)
			known = nil
		elseif effect == nil then
			tries[id] = (tries[id] or 0) + 1
			if tries[id] <= App.MAX_TRIES then Wait(id) end
		elseif not entry.effectText then
			texts[id] = text
		end
		entry.detail = ns.Effect.Describe(known, full)
		entry.bonus = ns.Effect.HasBonus(known)
		entry.resource = ns.Effect.Resource(known)
		entry.kind = ns.Groups.Kind(effect)
		entry.dimWhenFull = dim -- the view greys name and icon while `resource` is full
	end
	return entries
end

function App.Refresh()
	App.queued = false
	App.view:Render(App.Entries(), App.category)
end

-- Refresh the open list: on the next frame when Init got `later`, so many calls in one frame make
-- one refresh.
local function RefreshSoon()
	if not App.later then
		App.Refresh()
		return
	end
	if App.queued then return end
	App.queued = true
	App.later(function()
		if App.queued and App.view:IsShown() then App.Refresh() end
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

-- The action bar button (macro "/qfb toggle"): open next to the button, or close. It always stays
-- open until closed, as with Key behaviour Press once: a slot cannot tell press from release.
function App.Toggle()
	if App.view:IsShown() then
		App.Close()
	else
		App.Open({ anchor = ns.ActionBar.Anchor(), press = true })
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
