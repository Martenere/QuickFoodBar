-- Split list entries into food and drink, and filter them by tab. Pure Lua: no WoW API.
-- Entries keep their order (strongest first). An entry with `buff` (an elixir, a scroll, ...) is
-- outside "All": only the tab of its kind shows it.
local _, ns = ...

local Groups = {}
ns.Groups = Groups

Groups.TABS = {
	{ key = "all", label = "All" },
	{ key = "food", label = "Food" },
	{ key = "drink", label = "Drink" },
}

-- effect: from Effect.Parse (or nil). The seated clause decides ("while drinking" -> "drink",
-- "while eating" -> "food"); without it, "drink" when it restores mana and no health; else "food".
function Groups.Kind(effect)
	if not effect then return "food" end
	if effect.seated == "drinking" then return "drink" end
	if effect.seated == "eating" then return "food" end
	local health, mana = false, false
	for _, restore in ipairs(effect.restores) do
		if restore.resource == "health" then health = true elseif restore.resource == "mana" then mana = true end
	end
	if mana and not health then return "drink" end
	return "food"
end

-- Entries of the tab: "all" (food and drink), or a kind (by entry.kind).
function Groups.Filter(entries, tab)
	local out = {}
	for _, entry in ipairs(entries) do
		if (tab == "all" and not entry.buff) or (tab ~= "all" and entry.kind == tab) then out[#out + 1] = entry end
	end
	return out
end

-- Count of entries per tab: { all = n, food = n, drink = n }, and a key per buff kind present.
function Groups.Counts(entries)
	local counts = { all = 0, food = 0, drink = 0 }
	for _, entry in ipairs(entries) do
		if not entry.buff then counts.all = counts.all + 1 end
		counts[entry.kind] = (counts[entry.kind] or 0) + 1
	end
	return counts
end

-- The tabs to show for `entries`, in order: Groups.TABS, then a tab { key, label, buff = true } per
-- buff category (Categories.list) that has entries.
function Groups.Tabs(entries)
	local tabs, counts = {}, Groups.Counts(entries)
	for i, tab in ipairs(Groups.TABS) do tabs[i] = tab end
	for _, category in ipairs(ns.Categories and ns.Categories.list or {}) do
		if category.buff and (counts[category.key] or 0) > 0 then
			tabs[#tabs + 1] = { key = category.key, label = category.label, buff = true }
		end
	end
	return tabs
end
