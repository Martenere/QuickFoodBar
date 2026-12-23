-- List entries for the display specs, made from what a food does, never from finished text.
local Food = {}

function Food.Health(amount, seconds)
	return { resource = "health", amount = amount, timing = seconds and "over" or "instant", seconds = seconds }
end

function Food.Mana(amount, seconds)
	return { resource = "mana", amount = amount, timing = seconds and "over" or "instant", seconds = seconds }
end

-- fields: the entry's own (itemID, name, ...). effect: the parts it has (restores, buffs, xp, text).
function Food.Entry(ns, fields, effect)
	local entry = { icon = 1, count = 1 }
	for k, v in pairs(fields) do entry[k] = v end
	local full = { text = "", restores = {}, buffs = {}, procs = {}, other = {} }
	for k, v in pairs(effect) do full[k] = v end
	ns.Effect.Fill(entry, full, false)
	return entry
end

return Food
