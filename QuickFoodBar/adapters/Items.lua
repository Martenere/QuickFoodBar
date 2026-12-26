-- Read item details through the WoW API.
local _, ns = ...

local Items = {}
ns.Items = Items

-- The item's "Use:" effect text, without the "Use:" prefix and its space. nil if none or not
-- loaded yet. Partly loaded text keeps its holes (EffectParser flags it).
function Items.EffectText(itemID)
	local data = C_TooltipInfo and C_TooltipInfo.GetItemByID(itemID)
	if data and data.lines then
		local prefix = ITEM_SPELL_TRIGGER_ONUSE or "Use:"
		for _, line in ipairs(data.lines) do
			local text = line.leftText
			if text and text:sub(1, #prefix) == prefix then
				-- Drop only the one space after "Use:": more space means a part is still loading.
				return (text:sub(#prefix + 1):gsub("^ ", ""))
			end
		end
	end
	-- Clients without tooltip data: the description of the item's spell.
	local _, spellID = C_Item.GetItemSpell(itemID)
	if spellID and C_Spell and C_Spell.GetSpellDescription then
		return C_Spell.GetSpellDescription(spellID)
	end
end

-- The spell of the item's Use effect, or nil when it has none or is not loaded yet.
function Items.SpellID(itemID)
	local _, spellID = C_Item.GetItemSpell(itemID)
	return spellID
end

-- The item's icon (file ID), or nil.
function Items.Icon(itemID)
	return C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID) or nil
end

-- Every tooltip line of the item, as text ("left | right" when a line has both sides). nil while
-- the item's data is still loading (a load is requested). Secret text shows as "<secret>".
function Items.TooltipLines(itemID)
	local data = C_TooltipInfo and C_TooltipInfo.GetItemByID(itemID)
	if not (data and data.lines and #data.lines > 0) then
		C_Item.RequestLoadItemDataByID(itemID)
		return nil
	end
	local function Text(t)
		if t == nil then return nil end
		if issecretvalue and issecretvalue(t) then return "<secret>" end
		return t
	end
	local out = {}
	for _, line in ipairs(data.lines) do
		local left, right = Text(line.leftText) or "", Text(line.rightText)
		out[#out + 1] = (right and right ~= "") and (left .. " | " .. right) or left
	end
	return out
end

-- Whether the character can use the item (class, level, skill), as the client judges it. False
-- while the item's data is not loaded.
function Items.CanUse(itemID)
	return C_PlayerInfo.CanUseItem(itemID) and true or false
end

-- The item's cooldown is running now. False when the client does not say (no API, an error, a secret
-- answer): a read that fails must never stop the list.
function Items.OnCooldown(itemID)
	if not C_Item.GetItemCooldown then return false end
	local ok, _, duration = pcall(C_Item.GetItemCooldown, itemID)
	if not ok or (issecretvalue and issecretvalue(duration)) or type(duration) ~= "number" then return false end
	return duration > 0
end
