-- Which items are camp or weapon items, for development: the one rule behind the generated ID list
-- core/list/BuffItems.lua (scripts/harvest.sh enUS writes it from /qfb harvest). The client keeps
-- these items in Consumable "Other" with some 1500 unrelated ones, and only their text tells them
-- apart. The rule reads English, so it runs on the English harvest; players get only the IDs.
local _, ns = ...

local BuffRule = {}
ns.BuffRule = BuffRule

local CONSUMABLE, OTHER = 0, 8

-- The rule judges items of this class and subclass only.
function BuffRule.Judges(classID, subClassID)
	return classID == CONSUMABLE and subClassID == OTHER
end

-- The text the rule reads: the Use text, or the spell description when the Use line never loaded.
-- nil: the item cannot be judged.
function BuffRule.Text(item)
	local text = item.use ~= "" and item.use or item.spell
	return text ~= "" and text or nil
end

local function Camp(text)
	return text:find("campfire", 1, true) or text:find("camp feature", 1, true) or text:find("camping feature", 1, true)
end

-- An effect put on a weapon for a time: stones, oils and poisons. A fishing lure goes on a "fishing pole".
local function Weapon(text)
	if not text:find("weapon", 1, true) or text:find("fishing", 1, true) then return false end
	return text:find("%d+ min") or text:find("%d+ hour") or text:find("%d+ |4hour")
end

-- item: { use, spell } (English). Returns "camp", "weapon" or nil.
function BuffRule.Kind(item)
	local text = BuffRule.Text(item)
	if not text then return nil end
	text = text:lower()
	if Camp(text) then return "camp" end
	if Weapon(text) then return "weapon" end
	return nil
end
