-- Spike, for development only: can the addon keep a "use my best healing potion" and a "use my best
-- mana potion" key ready for combat? Out of combat it reads the bags and writes the strongest potions
-- as "/use item:ID" lines into two hidden secure macro buttons (each has a key binding under Options >
-- Keybindings) and into the macros "/qfb potion heal" and "/qfb potion mana" put on the cursor.
-- In combat nothing is written: a key press runs the lines that are there.
--
-- What happens is logged to the saved variables (QuickFoodBarSelfTest.potions.log), and the self-test
-- check "potions" saves how the client's potions are classified: scripts/selftest.sh --check potions.
local _, ns = ...

local Spike = {}
ns.PotionSpike = Spike

Spike.BUTTONS = { heal = "QuickFoodBarPotionHeal", mana = "QuickFoodBarPotionMana" }
Spike.MACROS = { heal = "QFB Heal", mana = "QFB Mana" }
Spike.MACRO_ICON = "INV_Misc_QuestionMark" -- with #showtooltip the client shows the item's icon
Spike.MAX_LOG = 200
Spike.SETTLE = 0.7 -- seconds from a click until the bags and the cooldown show its use

local LABELS = { heal = "healing", mana = "mana" }
for kind, name in pairs(Spike.BUTTONS) do
	_G["BINDING_NAME_CLICK " .. name .. ":LeftButton"] = "Spike: use the best " .. LABELS[kind] .. " potion"
end

-- Items whose class, subclass and text the check saves. expect: the kind Potions.Kind must give
-- ("none": no kind); without it the item is only reported.
Spike.REFERENCE = {
	{ id = 118, expect = "heal" }, { id = 858, expect = "heal" }, { id = 929, expect = "heal" },
	{ id = 1710, expect = "heal" }, { id = 3928, expect = "heal" }, { id = 13446, expect = "heal" },
	{ id = 2455, expect = "mana" }, { id = 3385, expect = "mana" }, { id = 3827, expect = "mana" },
	{ id = 6149, expect = "mana" }, { id = 13443, expect = "mana" }, { id = 13444, expect = "mana" },
	{ id = 2456, expect = "both" }, { id = 18253, expect = "both" },
	{ id = 2459, expect = "none" }, { id = 5634, expect = "none" }, { id = 3387, expect = "none" },
	{ id = 6049, expect = "none" }, { id = 2454, expect = "none" }, { id = 13510, expect = "none" },
	{ id = 1251, expect = "none" },
	{ id = 5512 }, { id = 20520 }, { id = 12662 }, { id = 11951 }, { id = 11952 }, { id = 5631 },
}

local buttons = {} -- kind -> secure button
local current = { heal = {}, mana = {} } -- kind -> the items its button uses now, strongest first

local function Store()
	local saved = ns.Diagnostics.Saved()
	saved.potions = saved.potions or { log = {} }
	return saved.potions
end

local function Log(entry)
	local log = Store().log
	entry.at = GetTime and math.floor(GetTime() * 10) / 10 or nil
	entry.combat = InCombatLockdown() and true or false
	log[#log + 1] = ns.SelfTest.Plain(entry, issecretvalue)
	while #log > Spike.MAX_LOG do table.remove(log, 1) end
end

local function Safely(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then ns.Diagnostics.LogError("potion spike: " .. tostring(err)) end
end

local function Never() return false end

-- The consumables in the bags that are not food or drink, one per item: { itemID, name, count, classID,
-- subClassID, itemLevel, minLevel, text, spellID, effect, kind }.
function Spike.Items()
	local food, items, byID = ns.Categories.FOOD, {}, {}
	for _, slot in ipairs(ns.Bags.Scan(Never)) do
		if slot.classID == food.classID and slot.subClassID ~= food.subClassID then
			local item = byID[slot.itemID]
			if item then
				item.count = item.count + slot.count
			else
				local _, _, _, itemLevel, minLevel = C_Item.GetItemInfo(slot.itemID)
				local text, spellID = ns.Items.EffectText(slot.itemID), ns.Items.SpellID(slot.itemID)
				local effect = ns.Effect.Read(text, spellID)
				item = { itemID = slot.itemID, name = slot.name, count = slot.count, classID = slot.classID,
					subClassID = slot.subClassID, itemLevel = itemLevel, minLevel = minLevel, text = text,
					spellID = spellID, effect = effect, kind = ns.Potions.Kind(effect) }
				byID[slot.itemID] = item
				items[#items + 1] = item
			end
		end
	end
	return items
end

-- An item of `kind` the player does not have: as the first line, it stands for a stack that ran out.
local function Decoy(kind, items)
	local owned = {}
	for _, item in ipairs(items) do owned[item.itemID] = true end
	for _, ref in ipairs(Spike.REFERENCE) do
		if ref.expect == kind and not owned[ref.id] then return { itemID = ref.id, name = "decoy " .. ref.id } end
	end
end

-- The plan (Potions.Plan) from the bag items the player's level allows. With the decoy on, each kind
-- starts with an item the player does not have.
function Spike.Plan()
	local level, usable = ns.Player.Level(), {}
	for _, item in ipairs(Spike.Items()) do
		if not (item.minLevel and level and item.minLevel > level) then usable[#usable + 1] = item end
	end
	local plan = ns.Potions.Plan(usable)
	if Store().decoy then
		for _, kind in ipairs(ns.Potions.KINDS) do
			local decoy = Decoy(kind, usable)
			if decoy then table.insert(plan[kind], 1, decoy) end
		end
	end
	return plan
end

-- Count and cooldown of each item the button of `kind` uses. Either can be secret in combat.
local function State(kind)
	local out = {}
	for _, item in ipairs(current[kind]) do
		local _, duration
		if C_Container.GetItemCooldown then _, duration = C_Container.GetItemCooldown(item.itemID) end
		out[#out + 1] = { itemID = item.itemID, cooldown = duration,
			count = C_Item.GetItemCount and C_Item.GetItemCount(item.itemID) or nil }
	end
	return out
end

local SHOW = "#showtooltip\n"
local function MacroBody(items)
	return SHOW .. ns.Potions.Macro(items, ns.Potions.MACRO_LIMIT - #SHOW)
end

local function MacroIndex(kind)
	return GetMacroIndexByName and GetMacroIndexByName(Spike.MACROS[kind]) or 0
end

-- Write the bags' potions into the buttons and the macros. In combat nothing can be written: the
-- buttons keep their lines, and the log says so.
function Spike.Rebuild(reason)
	local locked = InCombatLockdown() and true or false
	local plan = Spike.Plan()
	local entry = { event = "rebuild", reason = reason, locked = locked, texts = {}, applied = {} }
	local changed = false
	for _, kind in ipairs(ns.Potions.KINDS) do
		local button, text = buttons[kind], ns.Potions.Macro(plan[kind])
		entry.texts[kind] = text
		changed = changed or button:GetAttribute("macrotext") ~= text
		if not locked then
			current[kind] = plan[kind]
			button:SetAttribute("macrotext", text)
			local index = MacroIndex(kind)
			if index ~= 0 and EditMacro then EditMacro(index, nil, nil, MacroBody(plan[kind])) end
		end
		entry.applied[kind] = button:GetAttribute("macrotext") == text
	end
	if changed then Log(entry) end
end

local clicked = false -- a button was clicked in this combat

local function OnClick(kind, mouseButton, down)
	clicked = true
	Log({ event = "click", kind = kind, button = mouseButton, down = down,
		text = buttons[kind]:GetAttribute("macrotext"), state = State(kind) })
	C_Timer.After(Spike.SETTLE, function()
		Safely(function() Log({ event = "after click", kind = kind, state = State(kind) }) end)
	end)
end

local function MakeButton(kind)
	local button = CreateFrame("Button", Spike.BUTTONS[kind], UIParent, "SecureActionButtonTemplate")
	-- Both, so the client's "act on key down" setting decides which one uses the item.
	button:RegisterForClicks("AnyDown", "AnyUp")
	button:SetAttribute("type", "macro")
	button:SetAttribute("macrotext", "")
	button:SetScript("PostClick", function(_, mouseButton, down) Safely(OnClick, kind, mouseButton, down) end)
	return button
end

-- kind -> { [itemID] = count } when combat started, to see a use that no button click made (the macro).
local before = {}

local function Counts(kind)
	local counts = {}
	for _, item in ipairs(State(kind)) do counts[item.itemID] = item.count end
	return counts
end

local handlers = {
	PLAYER_ENTERING_WORLD = function()
		for _, ref in ipairs(Spike.REFERENCE) do ns.Diagnostics.RequestItem(ref.id) end
		Spike.Rebuild("login") -- the bags can still be empty here: combat start reads them again
	end,
	-- Fires just before combat lockdown, while attributes and macros can still change.
	PLAYER_REGEN_DISABLED = function()
		clicked = false
		Spike.Rebuild("combat start")
		for _, kind in ipairs(ns.Potions.KINDS) do before[kind] = Counts(kind) end
	end,
	PLAYER_REGEN_ENABLED = function()
		for _, kind in ipairs(ns.Potions.KINDS) do
			local after, used = Counts(kind), false
			for itemID, count in pairs(before[kind] or {}) do
				local now = after[itemID]
				local readable = not (issecretvalue and (issecretvalue(count) or issecretvalue(now)))
				used = used or (readable and now ~= count)
			end
			if used or clicked then
				Log({ event = "combat end", kind = kind, clicked = clicked, before = before[kind], after = after })
			end
		end
		Spike.Rebuild("combat end")
	end,
}

-- PLAYER_LOGIN, after Diagnostics.Init: the buttons and the events that keep them filled.
function Spike.Init()
	for _, kind in ipairs(ns.Potions.KINDS) do buttons[kind] = MakeButton(kind) end
	local frame = CreateFrame("Frame")
	for event in pairs(handlers) do frame:RegisterEvent(event) end
	frame:SetScript("OnEvent", function(_, event) Safely(handlers[event]) end)
	Spike.frame = frame
end

-- Find or make the macro of `kind` and put it on the cursor. Returns true, or false and the reason.
local function PickUp(kind)
	if InCombatLockdown() then return false, "not in combat" end
	local index = MacroIndex(kind)
	if index == 0 then
		local ok, made = pcall(CreateMacro, Spike.MACROS[kind], Spike.MACRO_ICON, MacroBody(current[kind]), nil)
		if not ok or not made or made == 0 then return false, "no free account macro slot" end
		index = made
	end
	PickupMacro(index)
	return true
end

-- "/qfb potion": what each key uses now. "/qfb potion heal" or "mana": its macro on the cursor.
-- "/qfb potion clear": empty the log. "/qfb potion decoy": turn the decoy first line on or off.
function Spike.Command(arg)
	if arg == "decoy" then
		Store().decoy = not Store().decoy or nil
		if not InCombatLockdown() then Spike.Rebuild("decoy") end
		print(ns.TITLE .. ": potion decoy " .. (Store().decoy and "on: the first line is an item you do not have." or "off."))
	elseif arg == "clear" then
		Store().log = {}
		print(ns.TITLE .. ": potion log emptied.")
	elseif Spike.BUTTONS[arg] then
		local ok, reason = PickUp(arg)
		print(ns.TITLE .. ": " .. (ok and "drop the " .. LABELS[arg] .. " potion macro on an action bar." or reason .. "."))
	else
		if not InCombatLockdown() then Spike.Rebuild("command") end
		for _, kind in ipairs(ns.Potions.KINDS) do
			local names = {}
			for i, item in ipairs(current[kind]) do names[i] = tostring(item.name or item.itemID) end
			local key = GetBindingKey and GetBindingKey("CLICK " .. Spike.BUTTONS[kind] .. ":LeftButton")
			print(ns.TITLE .. " " .. LABELS[kind] .. " potions (key " .. tostring(key or "not set") .. "): "
				.. (#names > 0 and table.concat(names, ", ") or "none in the bags"))
		end
	end
end

local function Described(item)
	return { itemID = item.itemID, name = item.name, count = item.count, classID = item.classID,
		subClassID = item.subClassID, itemLevel = item.itemLevel, minLevel = item.minLevel, text = item.text,
		spellID = item.spellID, kind = item.kind, restores = item.effect and item.effect.restores,
		other = item.effect and item.effect.other, partial = item.effect and item.effect.partial }
end

-- How the client's potions are classified, what the buttons hold and the log of what was pressed.
ns.SelfTest.Add("potions", function(t)
	local data = { locale = GetLocale and GetLocale(), hasPack = ns.EffectParser.HasPack(), bags = {}, reference = {},
		buttons = {}, macros = {} }
	t.data = data
	for _, item in ipairs(Spike.Items()) do data.bags[#data.bags + 1] = Described(item) end
	for _, ref in ipairs(Spike.REFERENCE) do
		local texts = ns.Diagnostics.ItemTexts(ref.id, true)
		local row = { itemID = ref.id, expect = ref.expect, name = texts.name, complete = texts.complete,
			text = texts.use, spellID = texts.spellID }
		if C_Item.GetItemInfo(ref.id) then
			row.classID, row.subClassID = select(6, C_Item.GetItemInfoInstant(ref.id))
		end
		local effect = ns.Effect.Read(texts.use, texts.spellID)
		row.kind = ns.Potions.Kind(effect)
		row.restores, row.other = effect and effect.restores, effect and effect.other
		data.reference[#data.reference + 1] = row
		if ref.expect and texts.complete then
			t:Expect((row.kind or "none") == ref.expect, ref.id .. " " .. tostring(texts.name) .. ": expected "
				.. ref.expect .. ", got " .. tostring(row.kind) .. " for \"" .. tostring(texts.use) .. "\"")
		end
	end
	for _, kind in ipairs(ns.Potions.KINDS) do
		local button = buttons[kind]
		data.buttons[kind] = button and { text = button:GetAttribute("macrotext"),
			key = GetBindingKey and GetBindingKey("CLICK " .. Spike.BUTTONS[kind] .. ":LeftButton") or nil }
		local index = MacroIndex(kind)
		data.macros[kind] = index ~= 0 and GetMacroBody and GetMacroBody(index) or nil
	end
	data.useOnKeyDown = GetCVar and GetCVar("ActionButtonUseKeyDown") or nil
	data.decoy = Store().decoy or false
	data.log = Store().log
end)
