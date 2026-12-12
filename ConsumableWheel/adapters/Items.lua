-- Read item details through the WoW API.
local _, ns = ...

local Items = {}
ns.Items = Items

-- The item's "Use:" effect text, without the "Use:" prefix. nil if none or not loaded yet.
function Items.EffectText(itemID)
	local data = C_TooltipInfo and C_TooltipInfo.GetItemByID(itemID)
	if data and data.lines then
		local prefix = ITEM_SPELL_TRIGGER_ONUSE or "Use:"
		for _, line in ipairs(data.lines) do
			local text = line.leftText
			if text and text:sub(1, #prefix) == prefix then
				return (text:sub(#prefix + 1):gsub("^%s+", ""))
			end
		end
	end
	-- Clients without tooltip data: the description of the item's spell.
	local _, spellID = C_Item.GetItemSpell(itemID)
	if spellID and C_Spell and C_Spell.GetSpellDescription then
		return C_Spell.GetSpellDescription(spellID)
	end
end
