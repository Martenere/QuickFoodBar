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
function App.Init(view, onBlocked)
	App.view, App.onBlocked = view, onBlocked
end

-- Usable items in the category, strongest first, each with `detail` (its effect text, short or full)
-- `bonus` (the effect gives more than health or mana) and `resource` ("health", "mana" or "both":
-- what must be full for the item to be wasted; the view asks the client, as health can be secret).
-- Some data is missing (item level or effect text, or effect text only partly loaded) when
-- App.waiting is true afterwards. With the debug option debugEffectTexts, the entries are the
-- sample texts of App.samples (all of EffectSamples until App.Open picks some) instead of the bags.
local function BagEntries()
	local slots = ns.Bags.Scan()
	for _, slot in ipairs(slots) do
		if ns.Categories.Matches(App.category, slot) and slot.itemLevel == nil then
			App.waiting = true
			break
		end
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
	App.waiting = false
	local entries = ns.Options.Get("debugEffectTexts") and SampleEntries() or BagEntries()
	local full, dim = ns.Options.Get("fullEffectText"), ns.Options.Get("dimWhenFull")
	for _, entry in ipairs(entries) do
		local effect = ns.Effect.Parse(entry.effectText or ns.Items.EffectText(entry.itemID))
		-- A partly loaded text would show half an effect: show none and wait for the rest.
		local known = effect
		if effect == nil or effect.partial then App.waiting, known = true, nil end
		entry.detail = ns.Effect.Describe(known, full)
		entry.bonus = ns.Effect.HasBonus(known)
		entry.resource = ns.Effect.Resource(known)
		entry.kind = ns.Groups.Kind(effect)
		entry.dimWhenFull = dim -- the view greys name and icon while `resource` is full
	end
	return entries
end

function App.Refresh()
	App.view:Render(App.Entries(), App.category)
end

-- opts (optional): { anchor (see ActionBar.Anchor), press (stay open like Key behaviour Press once) }.
function App.Open(opts)
	if ns.Player.InCombat() then
		if App.onBlocked then App.onBlocked() end
		return
	end
	-- A new pick on each open only: a refresh while the list is open keeps the same samples.
	if ns.Options.Get("debugEffectTexts") then App.samples = PickSamples() end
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
	if App.view:IsShown() then App.Refresh() end
end

-- Item data arrived. Refresh only an open wheel that waits for data, so tooltips loading
-- other items do not redraw the wheel.
function App.OnItemDataLoaded()
	if App.waiting and App.view:IsShown() then App.Refresh() end
end

-- Combat is about to start. Close at once: secure rows cannot be hidden in combat.
function App.OnCombatStart()
	App.view:HideNow()
end
