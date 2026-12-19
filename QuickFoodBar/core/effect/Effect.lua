-- Food effects for the list: parse a "Use:" text once, then ask the parsed effect what to show.
-- Pure Lua: no WoW API. Parsing is EffectParser, display text is EffectFormat; this file joins them.
local _, ns = ...

local Effect = {}
ns.Effect = Effect

-- Read effect texts and show their labels in `locale`'s language (the reference language where it
-- has no pack or no labels).
function Effect.SetLocale(locale)
	ns.EffectParser.SetLocale(locale)
	ns.EffectFormat.SetLocale(locale)
end

-- The parsed effect of a Use text (see EffectParser), or nil for no text. Cached and shared: do not
-- change it. effect.partial is set when the text looks partly loaded.
function Effect.Parse(text)
	if text == nil then return nil end
	return ns.EffectParser.Parse(text)
end

-- "875 HP (32/s) · +12 Sta/Spi". nil when nothing is known.
function Effect.Short(effect)
	return ns.EffectFormat.Summary(effect, "short")
end

-- Text to show under the item: the full effect text, or its summary. Text the parser does not know
-- (other languages, unusual wording) is shown in full. nil for no effect or no text.
function Effect.Describe(effect, full)
	if not effect or effect.text == "" then return nil end
	if full then return ns.EffectFormat.Full(effect) end
	return Effect.Short(effect) or ns.EffectFormat.Full(effect)
end

-- The effect gives more than health or mana: a stat buff, an experience bonus or a proc.
function Effect.HasBonus(effect)
	if not effect then return false end
	if effect.xp or #effect.procs > 0 then return true end
	for _, buff in ipairs(effect.buffs) do
		if buff.sign > 0 then return true end
	end
	return false
end

-- The resource whose fullness decides if using the item is wasted: "health", "mana" or "both".
-- nil for items with a bonus (the buff always counts) or with no health or mana effect.
function Effect.Resource(effect)
	if not effect or Effect.HasBonus(effect) then return nil end
	local health, mana = false, false
	for _, restore in ipairs(effect.restores) do
		if restore.resource == "health" then health = true elseif restore.resource == "mana" then mana = true end
	end
	if health and mana then return "both" end
	if health then return "health" end
	if mana then return "mana" end
end
