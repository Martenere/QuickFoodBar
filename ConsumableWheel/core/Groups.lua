-- Split list entries into food and drink, and filter them by tab. Pure Lua: no WoW API.
-- Entries keep their order (strongest first).
local _, ns = ...

local Groups = {}
ns.Groups = Groups

Groups.TABS = {
	{ key = "all", label = "All" },
	{ key = "food", label = "Food" },
	{ key = "drink", label = "Drink" },
}

-- effect: from Effect.Parse (or nil). "drink" when it gives mana and no health, else "food".
function Groups.Kind(effect)
	if effect and effect.mana and not effect.health then return "drink" end
	return "food"
end

-- Entries of the tab: "all", "food" or "drink" (by entry.kind).
function Groups.Filter(entries, tab)
	if tab == "all" then return entries end
	local out = {}
	for _, entry in ipairs(entries) do
		if entry.kind == tab then out[#out + 1] = entry end
	end
	return out
end

-- Count of entries per tab: { all = n, food = n, drink = n }.
function Groups.Counts(entries)
	local counts = { all = #entries, food = 0, drink = 0 }
	for _, entry in ipairs(entries) do counts[entry.kind] = counts[entry.kind] + 1 end
	return counts
end
