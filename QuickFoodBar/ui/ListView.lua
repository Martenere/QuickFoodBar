-- List of entries that opens with its first row under the cursor: the strongest item is the quickest
-- pick, and the rest follow below. All / Food / Drink tabs sit above the rows and filter on hover
-- (or click); the mouse wheel changes tab anywhere while the list is open. Every open starts on All.
-- Buff entries (entry.buff: elixirs, scrolls, ...) get one Buffs tab after Drink, shown only while
-- there are any. Under it a heading (entry.group) stands above the first row of each kind, when the
-- rows hold two or more kinds, and its rows are slim: one line each, as they have no effect text.
-- All tabs stay on one line: the list is as wide as the skin's rows, or
-- wider when the tabs and the gear need more. A tab taller than the room below moves the list up, and
-- it stays there until it closes. The lit buff row shows the item's tooltip beside the list.
-- A weapon item with two weapons to go on opens a step in the tab line's place: a title and a row
-- per weapon. A right-click on a step row (in press mode Escape too) goes back to the list.
-- Keys 1-9 use a row while the list is open; each row shows its key. A gear at the end of the tab
-- line opens the settings (lights up on hover). Open and render only out of combat (rows are secure
-- buttons, see RowButton).
--
-- The look comes from the skin (Options "style", see skins/Skins.lua): rows, tabs, the optional
-- panel, all sizes and the open animation. The view only uses the skin contract. Each skin gets its
-- own rows and tabs (secure frames cannot be destroyed), made on first use; a style change shows at
-- the next open.
--
-- Read at each open:
-- Where to open (Options "openAt"): "mouse" puts the first row's icon under the cursor; "fixed"
-- centres the list on Options openX, openY (offset from the screen centre; set in Edit Mode, see
-- EditModeAnchor), with the first row's middle there.
-- Key behaviour (Options "keyMode"; App opens and closes the list):
--   hold   The list shows while the key is held.
--   press  The list stays open. Escape, the key again, a right-click on a row, or (free mode) any
--          click outside the list closes it without using anything; that outside click still
--          reaches the world (target, move, loot), as with Blizzard's drop-down menus.
-- Left-click always uses (as abilities do).
-- After a use (Options "afterUse"): "close" closes the list; "open" keeps it open, "buffs" only when
-- the item used is a buff item. Kept open, the list closes as its key behaviour says. A use that may
-- want one more click from the player (see NeedsMore) always closes it.
-- Show instantly (Options "instant"): on shows and hides the list at once, with no fade, fold or slide.
-- Selection (Options "selectMode"):
--   free   The lit row is the row under the mouse; click it to use it.
--   slide  The lit row follows how far the mouse moved up or down since the list opened (one row
--          per Options "slideStep"); a click anywhere uses it. Rows and tabs take no mouse.
-- The "pick" button, an invisible secure button over the screen, takes clicks outside the rows: in
-- slide mode it holds the lit row's item (above the rows). In press + free mode it is not used: the
-- GLOBAL_MOUSE_DOWN event spots outside clicks. Only on a client without that event does the pick
-- button sit below the rows and close the list on any click. The gear stays above it.
--
-- View: { Render(entries, category), Show(), Hide(), HideNow(), IsShown(): boolean }
local _, ns = ...

local ListView = {}
ns.ListView = ListView

local INTRO, OUTRO = 0.2, 0.13 -- seconds
local MAX_KEYS = 9
-- Blizzard's interface gear (as on its own settings buttons); the first atlas this client has wins.
local GEAR_ATLASES = { "QuestLog-icon-setting", "GM-icon-settings" }
local GEAR_FALLBACK = "Interface\\Icons\\INV_Misc_Gear_01" -- item art; only if no atlas exists
local GEAR_GAP = 6 -- at least this much between the last tab and the gear
local TOOLTIP_GAP = 6 -- between the list and the lit buff row's tooltip
local HEADING_HEIGHT = 16 -- the strip a kind's heading stands on, above the first row of the kind
local SLOT_LABELS = { [16] = INVTYPE_WEAPONMAINHAND or "Main Hand", [17] = INVTYPE_WEAPONOFFHAND or "Off Hand" }

-- What tells rows apart across a refresh: the item, or in a step (every row holds the same item)
-- the weapon slot.
local function Key(entry)
	return entry.targetSlot and "slot" .. entry.targetSlot or entry.itemID
end

local View = {}

-- onClose: called when a click or key should close the list (after a use, or a close click).
-- onSettings: called on a gear click. name: prefix of the global frame names (default
-- "QuickFoodBar"); a second view, like the Edit Mode preview, needs its own.
function ListView.New(onClose, onSettings, name)
	name = name or "QuickFoodBar"
	local frame = CreateFrame("Frame", name .. "List", UIParent)
	frame:SetFrameStrata("DIALOG")
	frame:EnableMouse(false)
	frame:Hide()

	local view = { frame = frame, name = name, rows = {}, tabs = {}, parts = {}, used = 0, placed = {}, tab = "all",
		headings = {}, headed = 0, floor = 0 }
	for k, v in pairs(View) do view[k] = v end

	view.handlers = {
		OnClick = function(row, button) view:Clicked(row, button) end,
		OnEnter = function(row) view:Select(row) end,
		-- The released row stays lit while the list fades out.
		OnLeave = function(row)
			if not view.closing and view.selected == row then view:Select(nil) end
		end,
	}

	view.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	view.stepTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	view.stepTitle:Hide()

	-- Pick: secure button over the whole screen; set up per open in View:SetUpPick.
	local pick = CreateFrame("Button", name .. "Pick", frame, "SecureActionButtonTemplate")
	pick:SetAllPoints(UIParent)
	pick:SetAttribute("useOnKeyDown", false)
	pick:SetScript("PostClick", function(_, button)
		view:Clicked(view.mode == "slide" and view.selected or nil, button)
	end)
	pick:Hide()
	view.pick = pick
	view.baseLevel = frame:GetFrameLevel()

	-- Escape closes the list in press mode (override binding).
	view.closeButton = CreateFrame("Button", name .. "Close", frame)
	view.closeButton:SetScript("OnClick", function()
		if view.step then view:SetStep(nil) else onClose() end
	end)

	-- The mouse wheel changes tab anywhere on screen while the list is open: override bindings click
	-- these two hidden buttons (no frame of ours takes the wheel, so it always reaches the bindings).
	view.wheelUp = CreateFrame("Button", name .. "TabLeft", frame)
	view.wheelUp:SetScript("OnClick", function() view:CycleTab(1) end)
	view.wheelDown = CreateFrame("Button", name .. "TabRight", frame)
	view.wheelDown:SetScript("OnClick", function() view:CycleTab(-1) end)

	-- Gear: above the pick button, so it takes clicks in both modes.
	local gear = CreateFrame("Button", nil, frame)
	gear:SetFrameLevel(view.baseLevel + 25)
	gear.Icon = gear:CreateTexture(nil, "ARTWORK")
	gear.Icon:SetAllPoints()
	ListView.SetGearArt(gear.Icon)
	-- Hover: gold, to show it is clickable. Pressed: sink 1 px, like Blizzard buttons.
	local function Tint(self, hover)
		local c = hover and view.skin.gear.hover or view.skin.gear.idle
		self.Icon:SetVertexColor(c[1], c[2], c[3])
	end
	gear:SetScript("OnEnter", function(self) Tint(self, true) end)
	gear:SetScript("OnLeave", function(self) Tint(self, false) end)
	gear.Tint = Tint
	gear:SetScript("OnMouseDown", function(self) self.Icon:SetPoint("TOPLEFT", 1, -1) self.Icon:SetPoint("BOTTOMRIGHT", 1, -1) end)
	gear:SetScript("OnMouseUp", function(self) self.Icon:ClearAllPoints() self.Icon:SetAllPoints() end)
	gear:SetScript("OnClick", function() onSettings() end)
	view.gear = gear

	-- Press + free mode: a mouse press outside the list closes it (the click goes on to the world).
	view.watchClicks = C_EventUtils and C_EventUtils.IsEventValid and C_EventUtils.IsEventValid("GLOBAL_MOUSE_DOWN") or false
	view.onClose = onClose
	frame:SetScript("OnEvent", function(_, event) if event == "GLOBAL_MOUSE_DOWN" then view:OnMouseDownAnywhere() end end)

	frame:SetScript("OnUpdate", function() view:OnUpdate() end)
	view:UseSkin(ns.Skins.ForStyle(ns.Options.Get("style")))
	return view
end

-- Switch to `skin`: hide the old skin's parts, and make this skin's tabs and panel on first use.
function View:UseSkin(skin)
	if skin == self.skin then return end
	local old = self.skin and self.parts[self.skin.key]
	if old then
		for _, row in ipairs(old.rows) do row:Hide() end
		for _, b in pairs(old.tabs) do b:Hide() end
		if old.panel then old.panel:Hide() end
	end
	self.skin = skin
	local parts = self.parts[skin.key]
	if not parts then
		parts = { rows = {}, tabs = {} }
		for _, tab in ipairs(ns.Groups.TABS) do
			local function choose() self:SetTab(tab.key) end
			parts.tabs[tab.key] = skin.NewTab(self.frame, choose, choose)
		end
		parts.panel = skin.NewPanel and skin.NewPanel(self.frame) or nil
		self.parts[skin.key] = parts
	end
	self.rows, self.tabs, self.panel = parts.rows, parts.tabs, parts.panel
	local size = skin.metrics.gearSize
	self.gear:SetSize(size, size)
	self.gear:Tint(false)
end

-- Returns the atlas used, or nil when it fell back to the item icon.
function ListView.SetGearArt(texture)
	for _, atlas in ipairs(GEAR_ATLASES) do
		if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
			texture:SetAtlas(atlas)
			return atlas
		end
	end
	texture:SetTexture(GEAR_FALLBACK)
	texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

function View:Render(entries, category)
	self.entries, self.category = entries, category
	self:Layout()
end

-- Put `region` at (left, top) from the frame's top-left, and remember it for the fold animation.
function View:Put(region, left, top)
	region.left, region.top = left, top
	self.placed[#self.placed + 1] = region
	region:Show()
end

-- The heading `text` at (left, top), on a strip HEADING_HEIGHT deep.
function View:AddHeading(text, left, top)
	self.headed = self.headed + 1
	local heading = self.headings[self.headed]
	if not heading then
		heading = self.frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		self.headings[self.headed] = heading
	end
	heading:SetText(text)
	-- The skin's highlight colour: gold, or in Hypermodern the player's accent.
	local c = self.skin.gear.hover
	heading:SetTextColor(c[1], c[2], c[3])
	self:Put(heading, left + 2, top + (HEADING_HEIGHT - heading:GetStringHeight()) / 2)
end

-- Whether the rows of `entries` hold two or more kinds (entry.group), so each kind gets a heading.
local function HasKinds(entries)
	local first
	for _, entry in ipairs(entries) do
		if first and entry.group and entry.group ~= first then return true end
		first = first or entry.group
	end
	return false
end

-- above: the depth of the heading strip over the row, or nil. slim: a slim row (see Skins).
function View:AddRow(entry, left, top, key, above, slim)
	self.used = self.used + 1
	local row = self.rows[self.used]
	if not row then
		row = self.skin.NewRow(self.frame, self.name .. self.skin.label .. "Row" .. self.used, self.handlers)
		self.rows[self.used] = row
	end
	row:SetSlim(slim or false)
	row:SetEntry(entry, key)
	row:SetRightClickCloses(self.press or self.step ~= nil)
	-- The gap below a row, a key cap outside it and a heading over it belong to it: no click falls
	-- through to the world.
	local m = self.skin.metrics
	row:SetHitRectInsets(key and m.keyOutside and -m.keySpace or 0, 0, above and -above or 0, -m.rowGap)
	row.height = row:Fit(self.width)
	if row ~= self.selected then row:SetSelected(false) end
	row:EnableMouse(self:PointerTakesMouse())
	self:Put(row, left, top)
	return row
end

-- This skin's button for the tab, made on first use.
function View:TabButton(key)
	local b = self.tabs[key]
	if not b then
		local function choose() self:SetTab(key) end
		b = self.skin.NewTab(self.frame, choose, choose)
		self.tabs[key] = b
	end
	return b
end

-- `tabs` (Groups.Tabs) in a line from `left`, the gear above the rows' right edge; returns the depth
-- below them. Sets self.width, the width of the rows: it depends on which tabs show and their
-- counts, not on the chosen one. stepTitle: the text that takes the tabs' place while a step shows.
function View:AddTabs(tabs, counts, top, left, stepTitle)
	local m = self.skin.metrics
	local shown, x = {}, left
	for _, tab in ipairs(tabs) do
		local b = self:TabButton(tab.key)
		shown[b] = true
		b:Set(tab.label, counts[tab.key], self.tab == tab.key)
		if stepTitle then b:Hide() else self:Put(b, x, top + (m.tabHeight - b:GetHeight()) / 2) end
		x = x + b:GetWidth() + m.tabGap
	end
	for _, b in pairs(self.tabs) do
		if not shown[b] then b:Hide() end
	end
	self.tabsWidth = x - m.tabGap - left
	self.width = math.max(m.rowWidth, self.tabsWidth + GEAR_GAP + m.gearSize + 2)
	if stepTitle then
		self.stepTitle:SetText(stepTitle)
		self:Put(self.stepTitle, left + 2, top + (m.tabHeight - self.stepTitle:GetStringHeight()) / 2)
	end
	self.gear:EnableMouse(not self.closing)
	self:Put(self.gear, left + self.width - m.gearSize - 2, top + (m.tabHeight - m.gearSize) / 2)
	return top + m.tabHeight + m.tabsGap
end

-- The rows of the step: an entry per weapon the step's item can go on (active: that weapon carries a
-- stone or an oil already), and the item's own entry.
-- nil when no step shows. A step whose item is gone, or with fewer than two weapons left, ends.
function View:StepEntries(entries)
	if not self.step then return nil end
	for _, entry in ipairs(entries) do
		if entry.itemID == self.step.itemID and entry.weapons and #entry.weapons > 1 then
			local rows = {}
			for i, weapon in ipairs(entry.weapons) do
				rows[i] = { itemID = entry.itemID, count = 1, targetSlot = weapon.slot, name = weapon.name,
					icon = weapon.icon, quality = weapon.quality, detail = SLOT_LABELS[weapon.slot],
					dimWhenFull = entry.dimWhenFull, active = weapon.enchanted or nil }
			end
			return rows, entry
		end
	end
	self.step = nil
end

-- Show the step for `entry` (see StepEntries), or with nil go back to the list.
function View:SetStep(entry)
	self.step = entry and { itemID = entry.itemID } or nil
	self:Layout()
	if self.mode == "slide" and self:IsShown() then self:StartSlide() end
end

-- Whether using `entry` may want one more click from the player: a target cursor (a camp item to
-- place, a weapon item with no weapon to go on) or a confirmation (a weapon that carries an effect
-- already). In slide mode that click would land on the pick button and use the lit row again.
local function NeedsMore(entry)
	if entry.closesOnUse then return true end
	if entry.targetSlot then return entry.active == true end
	local weapons = entry.weapons
	return weapons ~= nil and (#weapons ~= 1 or weapons[1].enchanted == true)
end

-- Whether the list stays open after `entry` was used (Options "afterUse"). A step row counts as a
-- buff item: it carries no `buff` field, as that would give it a tooltip.
function View:StaysOpenAfter(entry)
	local buff = entry.buff or entry.targetSlot ~= nil
	if self.afterUse ~= "open" and not (self.afterUse == "buffs" and buff) then return false end
	return not NeedsMore(entry)
end

-- A click on `row` after its secure action ran; in slide mode the pick button's click, for the lit
-- row. A row that asks which weapon opens the step and a right-click in the step goes back. Any other
-- click closes: after a use (unless StaysOpenAfter), or without one (a right-click in press mode).
function View:Clicked(row, button)
	local right = button == "RightButton"
	if self.step and right then return self:SetStep(nil) end
	if not self.step and not right and row and row.choose then return self:SetStep(row.entry) end
	if row and not right and self:StaysOpenAfter(row.entry) then
		if self.step then self:SetStep(nil) end
		return
	end
	self.onClose()
end

-- Rows and tabs take the mouse only in free mode, and not while the list fades out.
function View:PointerTakesMouse()
	return not self.closing and self.mode ~= "slide"
end

function View:Layout()
	local kept, keptIndex = self.selected, nil
	local keptKey = kept and Key(kept.entry) -- the row gets its new entry below
	for i = 1, self.used do
		if self.rows[i] == kept then keptIndex = i end
	end
	self.used, self.headed, self.placed = 0, 0, {}
	self.empty:Hide()
	self.stepTitle:Hide()
	self.tipStale = true

	local entries = self.entries or {}
	local m = self.skin.metrics
	local label = self.category and self.category.label or "items"
	local tabs, counts = ns.Groups.Tabs(entries), ns.Groups.Counts(entries)
	local tab
	for _, t in ipairs(tabs) do
		if t.key == self.tab then tab = t end
	end
	-- The shown tab lost its last entry: back to the first one.
	if not tab then tab, self.tab, self.step = tabs[1], tabs[1].key, nil end
	local stepRows, stepItem = self:StepEntries(entries)
	self:SetPickClicks()
	if self.panel then
		self.panel:SetTitle(tab.buff and tab.label or label)
		self.panel:Show()
	end
	-- Room on the left for key caps outside the rows; the title line above the tabs.
	local left = m.inset + (m.keyOutside and m.keySpace or 0)
	local depth = self:AddTabs(tabs, counts, m.inset + m.titleHeight, left,
		stepItem and "Apply " .. (stepItem.name or "it") .. " to")
	local shown = stepRows or ns.Groups.Filter(entries, self.tab)
	local headings = not stepRows and HasKinds(shown)
	local slim = tab.buff and not stepRows
	local first, group
	for i, entry in ipairs(shown) do
		local above
		if headings and entry.group and entry.group ~= group then
			group, above = entry.group, HEADING_HEIGHT
			self:AddHeading(group, left, depth)
			depth = depth + above
		end
		local row = self:AddRow(entry, left, depth, i <= MAX_KEYS and tostring(i) or nil, above, slim)
		first = first or row
		depth = depth + row.height + m.rowGap
	end
	for i = self.headed + 1, #self.headings do self.headings[i]:Hide() end
	if not first then
		self.empty:SetText(counts.all == 0 and "No " .. label or "Nothing here")
		self:Put(self.empty, left + 4, depth + 4)
		depth = depth + 24
	end
	for i = self.used + 1, #self.rows do self.rows[i]:Hide() end

	self.frame:SetSize(left + self.width + m.inset, depth + m.inset)
	if self:IsShown() then self:KeepOnScreen() end
	-- The cursor goes over the first row's icon, at its middle.
	self.anchorLeft = left
	self.anchorDepth = first and (first.top + first:GetHeight() / 2) or depth / 2
	self:PlaceAll(self.anim and self.anim.k or 1)
	self:BindKeys()
	for _, b in pairs(self.tabs) do b:EnableMouse(self:PointerTakesMouse()) end
	self:KeepSelection(kept, keptIndex, keptKey)
end

-- After a refresh while open, light what a click should use. Free mode: the same row frame, as it is
-- still under the mouse (the client sends leave and enter itself). Slide mode: the same item, with the
-- mouse travel shifted to point at it; when the item is gone, the row the travel points at.
function View:KeepSelection(kept, keptIndex, keptKey)
	if not keptIndex then return self:Select(nil) end
	if self.mode ~= "slide" then return self:Select(keptIndex <= self.used and kept or nil) end
	for i = 1, self.used do
		if Key(self.rows[i].entry) == keptKey then
			self.slideFrom = self.slideFrom + (i - keptIndex) * self.slideStep
			return self:Select(self.rows[i])
		end
	end
	self:Select(nil)
	self:Slide()
end

function View:CursorY()
	local _, y = GetCursorPosition()
	return y / UIParent:GetEffectiveScale()
end

-- Slide mode: light the first row and measure from where the mouse is now.
function View:StartSlide()
	self.slideFrom = self:CursorY()
	self:Select(self.rows[1] and self.used > 0 and self.rows[1] or nil)
end

-- Slide mode: light the row the mouse travel points at.
function View:Slide()
	if self.used == 0 then return end
	local steps = math.floor((self.slideFrom - self:CursorY()) / self.slideStep) -- a full step before the first move
	self:Select(self.rows[math.max(1, math.min(self.used, 1 + steps))])
end

-- k: 0..1, how far the open animation has come (the skin's fold and slide).
function View:PlaceAll(k)
	local m = self.skin.metrics
	local scale, dx = 1 - m.fold * (1 - k), m.slideX * (1 - k)
	for _, region in ipairs(self.placed) do
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", self.frame, "TOPLEFT", region.left + dx, -region.top * scale)
	end
end

function View:SetTab(key)
	if self.tab == key then return end
	self.tab, self.step = key, nil
	self:Layout()
	-- Slide mode: a new tab starts again from its first row.
	if self.mode == "slide" and self:IsShown() then self:StartSlide() end
end

-- Mouse wheel: up goes left, down goes right, round the ends, over the tabs that show.
function View:CycleTab(delta)
	local tabs = ns.Groups.Tabs(self.entries or {})
	for i, tab in ipairs(tabs) do
		if tab.key == self.tab then
			self:SetTab(tabs[((i - 1 - delta) % #tabs) + 1].key)
			return
		end
	end
end

-- While the list is open: keys 1-9 use the rows, the mouse wheel changes tab, and in press mode
-- Escape closes.
function View:BindKeys()
	ClearOverrideBindings(self.frame)
	if not self:IsShown() or self.preview then return end
	SetOverrideBindingClick(self.frame, true, "MOUSEWHEELUP", self.wheelUp:GetName(), "LeftButton")
	SetOverrideBindingClick(self.frame, true, "MOUSEWHEELDOWN", self.wheelDown:GetName(), "LeftButton")
	for i = 1, math.min(self.used, MAX_KEYS) do
		SetOverrideBindingClick(self.frame, true, tostring(i), self.rows[i]:GetName(), "LeftButton")
	end
	if self.press then SetOverrideBindingClick(self.frame, true, "ESCAPE", self.closeButton:GetName(), "LeftButton") end
end

-- Pick button for this open (see the top of the file).
function View:SetUpPick()
	local slide, press, pick = self.mode == "slide", self.press, self.pick
	local watch = press and not slide and self.watchClicks
	pick:SetShown(slide or (press and not watch))
	pick:SetFrameLevel(self.baseLevel + (slide and 20 or 0))
	self:SetPickClicks()
	pick:SetAttribute("type1", slide and "item" or nil)
end

-- The pick button takes right-clicks where they mean something: closing in press mode, going back
-- in a step.
function View:SetPickClicks()
	if self.press or self.step then
		self.pick:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	else
		self.pick:RegisterForClicks("LeftButtonUp")
	end
end

-- Open on All, placed by Options "openAt", or next to opts.anchor (an action bar button, see
-- ActionBar.Anchor). opts.press: stay open as in press mode. Does nothing while already open.
function View:Show(opts)
	if self:IsShown() then return end
	opts = opts or {}
	self.anchor = opts.anchor
	self.tab, self.step = "all", nil
	self:UseSkin(ns.Skins.ForStyle(ns.Options.Get("style")))
	self.mode = ns.Options.Get("selectMode")
	self.slideStep = ns.Options.Get("slideStep")
	self.press = opts.press or ns.Options.Get("keyMode") == "press"
	self.instant = ns.Options.Get("instant")
	self.afterUse = ns.Options.Get("afterUse")
	self.closing = false
	if self.instant then self.anim = nil end
	self:Select(nil)
	self:SetUpPick()
	self.frame:Show()
	self:Layout()
	if self.mode == "slide" then self:StartSlide() end
	-- The mouse on the button means it was clicked; otherwise its slot's hotkey was pressed. A click
	-- with the list under the cursor would cover the button, so that opens by the bar.
	local fixed = ns.Options.Get("openAt") == "fixed"
	local clicked = self.anchor and self.anchor.frame and self.anchor.frame:IsMouseOver()
	if self.anchor and (ns.Options.Get("buttonByBar") or (clicked and not fixed)) then
		self:PlaceBeside(self.anchor)
	else
		self:Place(fixed)
	end
	self:SetClickable(true)
	if self.instant then self.frame:SetAlpha(1) else self:Animate(false) end
end

-- Put the list at the fixed position (Options openX, openY), or under the cursor. Returns its
-- top-left corner (UIParent units from the bottom-left).
function View:Place(fixed)
	local width, height = self.frame:GetWidth(), self.frame:GetHeight()
	local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
	local x, y, inset
	if fixed then
		x, y, inset = screenW / 2 + ns.Options.Get("openX"), screenH / 2 + ns.Options.Get("openY"), width / 2
	else
		local scale = UIParent:GetEffectiveScale()
		x, y = GetCursorPosition()
		x, y, inset = x / scale, y / scale, self.anchorLeft + self.skin.metrics.cursorInset
	end
	local left, top = ns.ListLayout.Place(x, y, width, height, self.anchorDepth * 2, inset, screenW, screenH)
	self.frame:ClearAllPoints()
	self.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	self.left, self.top, self.floor = left, top, 0
	return left, top
end

-- Keeps a list that changed size while open on the screen: it moves left, or up. self.floor: how far
-- down it may reach (UIParent units from the bottom).
function View:KeepOnScreen()
	if not self.left or not self.top then return end
	local left, top = self.left, self.top
	local over = left + self.frame:GetWidth() - UIParent:GetWidth()
	if over > 0 and left > 0 then left = math.max(0, left - over) end
	top = math.min(UIParent:GetHeight(), math.max(top, self.floor + self.frame:GetHeight()))
	if left == self.left and top == self.top then return end
	self.left, self.top = left, top
	self.frame:ClearAllPoints()
	self.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

local BESIDE_GAP = 6 -- between the list and an action bar

function View:PlaceBeside(anchor)
	local left, top = ns.ListLayout.Beside(anchor, self.frame:GetWidth(), self.frame:GetHeight(), BESIDE_GAP,
		UIParent:GetWidth(), UIParent:GetHeight())
	self.frame:ClearAllPoints()
	self.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	self.left, self.top = left, top
	local bottom = top - self.frame:GetHeight()
	self.floor = bottom >= anchor.top and bottom or 0
end

-- Show as a still picture at the fixed position: no animation, no clicks, no keys (Edit Mode).
-- Returns its top-left corner, as Place.
function View:ShowPreview()
	self.preview, self.tab, self.mode, self.press, self.closing, self.anchor = true, "all", "free", false, false, nil
	self.step = nil
	self:UseSkin(ns.Skins.ForStyle(ns.Options.Get("style")))
	self:SetUpPick()
	self.frame:SetAlpha(1)
	self.frame:Show()
	self:Layout()
	local left, top = self:Place(true)
	self:SetClickable(false)
	return left, top
end

-- Fade out, then hide; nothing takes clicks or keys while it fades. With Options "instant" on,
-- hide at once.
function View:Hide()
	if not self.frame:IsShown() or self.closing then return end
	if self.instant then return self:HideNow() end
	self.closing = true
	self:ShowTooltip(nil)
	self:SetClickable(false)
	ClearOverrideBindings(self.frame)
	self:Animate(true)
end

-- Hide at once, with no animation (before combat starts).
function View:HideNow()
	self.anim, self.closing, self.step = nil, false, nil
	ClearOverrideBindings(self.frame)
	self.frame:UnregisterEvent("GLOBAL_MOUSE_DOWN")
	self:Select(nil)
	self.frame:Hide()
end

function View:SetClickable(clickable)
	local pointer = clickable and self.mode ~= "slide"
	for _, row in ipairs(self.rows) do row:EnableMouse(pointer) end
	for _, b in pairs(self.tabs) do b:EnableMouse(pointer) end
	self.pick:EnableMouse(clickable and self.pick:IsShown())
	self.gear:EnableMouse(clickable)
	local watch = clickable and self.press and self.mode ~= "slide" and self.watchClicks and not self.preview
	if watch then self.frame:RegisterEvent("GLOBAL_MOUSE_DOWN") else self.frame:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
end

-- Press + free mode: close on a mouse press that is not over the list (tabs, gear, rows and the
-- gaps between them all count as the list).
function View:OnMouseDownAnywhere()
	if not self:IsShown() or self.frame:IsMouseOver() then return end
	-- A click on the action bar button that opened the list is its toggle: let the macro close it.
	if self.anchor and self.anchor.frame and self.anchor.frame:IsMouseOver() then return end
	self.onClose()
end

function View:IsShown()
	return self.frame:IsShown() and not self.closing
end

function View:Animate(outro)
	self.anim = { outro = outro, started = GetTime(), duration = outro and OUTRO or INTRO, k = outro and 1 or 0 }
	self:Step(0)
end

-- t: animation progress, 0..1.
function View:Step(t)
	local eased = ns.Tween.Ease(t)
	if self.anim.outro then
		self.frame:SetAlpha(1 - t)
		self.anim.k = 1 - eased
	else
		self.frame:SetAlpha(t)
		self.anim.k = eased
	end
	self:PlaceAll(self.anim.k)
end

function View:OnUpdate()
	if self.mode == "slide" and self:IsShown() then self:Slide() end
	if not self.anim then return end
	local t = ns.Tween.Progress(self.anim.started, GetTime(), self.anim.duration)
	self:Step(t)
	if t >= 1 then
		local outro = self.anim.outro
		self.anim = nil
		if outro then
			self:Select(nil)
			self.frame:Hide()
		end
	end
end

-- Light `row`; nil lights none. In slide mode the pick button uses the lit row.
function View:Select(row)
	if row ~= self.selected then
		if self.selected then self.selected:SetSelected(false) end
		self.selected = row
		if row then row:SetSelected(true) end
	end
	-- After a refresh the same row can hold another item, or the same item for another weapon.
	local item = row and "item:" .. row.entry.itemID or nil
	local pick = row and item .. ":" .. tostring(row.target) .. ":" .. tostring(row.choose) or nil
	if pick ~= self.pickKey then
		self.pickKey = pick
		self.pick:SetAttribute("item", item)
		self.pick:SetAttribute("target-slot", row and row.target or nil)
		self.pick:SetAttribute("type1", self.mode == "slide" and not (row and row.choose) and "item" or nil)
	end
	-- Set per lit item and again after a refresh (late item data), never per frame.
	local tip = row and row.entry.buff and not self.preview and not self.closing and row.entry.itemID or nil
	if tip ~= self.tipItem or (tip and self.tipStale) then self:ShowTooltip(tip) end
	self.tipStale = false
end

-- The item's tooltip beside the list, on the left when the right has no room; nil hides it. The
-- list's own frame: the shared GameTooltip goes to whatever is under the cursor, which in slide mode
-- roams the world.
function View:ShowTooltip(itemID)
	self.tipItem = itemID
	local tip = self.tooltip
	if not itemID then
		if tip then tip:Hide() end
		return
	end
	if not tip then
		tip = CreateFrame("GameTooltip", self.name .. "Tooltip", UIParent, "GameTooltipTemplate")
		self.tooltip = tip
	end
	tip:SetOwner(self.frame, "ANCHOR_NONE")
	if tip.SetItemByID then tip:SetItemByID(itemID) else tip:SetHyperlink("item:" .. itemID) end
	tip:Show()
	local right = (self.left or 0) + self.frame:GetWidth() + TOOLTIP_GAP + tip:GetWidth()
	tip:ClearAllPoints()
	if right <= UIParent:GetWidth() then
		tip:SetPoint("TOPLEFT", self.frame, "TOPRIGHT", TOOLTIP_GAP, 0)
	else
		tip:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", -TOOLTIP_GAP, 0)
	end
end
