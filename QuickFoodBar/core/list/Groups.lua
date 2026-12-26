-- Split list entries into food and drink, and filter them by tab. Pure Lua: no WoW API.
-- Entries keep their order (strongest first). An entry with `buff` (an elixir, a scroll, ...) is
-- outside "All": only the Buffs tab shows it, and that tab shows only while such entries exist.
local _, ns = ...

local Groups = {}
ns.Groups = Groups

Groups.TABS = {
	{ key = "all", label = "All" },
	{ key = "food", label = "Food" },
	{ key = "drink", label = "Drink" },
}
Groups.BUFFS = { key = "buffs", label = "Other", buff = true }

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

-- Entries of the tab, in their order: "all" (food and drink), "food", "drink", or "buffs" (every
-- buff entry).
function Groups.Filter(entries, tab)
	local out = {}
	for _, entry in ipairs(entries) do
		local shown
		if tab == Groups.BUFFS.key then
			shown = entry.buff
		else
			shown = not entry.buff and (tab == "all" or entry.kind == tab)
		end
		if shown then out[#out + 1] = entry end
	end
	return out
end

-- Count of entries per tab: { all = n, food = n, drink = n }, and buffs = n when there are buff
-- entries.
function Groups.Counts(entries)
	local counts = { all = 0, food = 0, drink = 0 }
	for _, entry in ipairs(entries) do
		if entry.buff then
			counts.buffs = (counts.buffs or 0) + 1
		else
			counts.all = counts.all + 1
			counts[entry.kind] = (counts[entry.kind] or 0) + 1
		end
	end
	return counts
end

-- The tabs to show for `entries`, in order: Groups.TABS, then Groups.BUFFS when an entry has `buff`.
function Groups.Tabs(entries)
	local tabs = {}
	for i, tab in ipairs(Groups.TABS) do tabs[i] = tab end
	for _, entry in ipairs(entries) do
		if entry.buff then
			tabs[#tabs + 1] = Groups.BUFFS
			break
		end
	end
	return tabs
end
