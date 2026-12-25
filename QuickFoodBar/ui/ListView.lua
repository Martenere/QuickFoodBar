-- List of entries that opens with its first row under the cursor: the strongest item is the quickest
-- pick, and the rest follow below. All / Food / Drink tabs sit above the rows and filter on hover
-- (or click); the mouse wheel changes tab anywhere while the list is open. Every open starts on All.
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
-- Animation (Options "animate"): off shows and hides the list at once, with no fade, fold or slide.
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

	local view = { frame = frame, name = name, rows = {}, tabs = {}, parts = {}, used = 0, placed = {}, tab = "all" }
	for k, v in pairs(View) do view[k] = v end

	view.handlers = {
		OnClick = function() onClose() end, -- used (or, in press mode, a right-click that closes)
		OnEnter = function(row) view:Select(row) end,
		-- The released row stays lit while the list fades out.
		OnLeave = function(row)
			if not view.closing and view.selected == row then view:Select(nil) end
		end,
	}

	view.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")

	-- Pick: secure button over the whole screen; set up per open in View:SetUpPick.
	local pick = CreateFrame("Button", name .. "Pick", frame, "SecureActionButtonTemplate")
	pick:SetAllPoints(UIParent)
	pick:SetAttribute("useOnKeyDown", false)
	pick:SetScript("PostClick", function(_, button)
		onClose()
	end)
	pick:Hide()
	view.pick = pick
	view.baseLevel = frame:GetFrameLevel()

	-- Escape closes the list in press mode (override binding).
	view.closeButton = CreateFrame("Button", name .. "Close", frame)
	view.closeButton:SetScript("OnClick", function() onClose() end)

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

function View:AddRow(entry, left, top, key)
	self.used = self.used + 1
	local row = self.rows[self.used]
	if not row then
		row = self.skin.NewRow(self.frame, self.name .. self.skin.label .. "Row" .. self.used, self.handlers)
		self.rows[self.used] = row
	end
	row:SetEntry(entry, key)
	row:SetRightClickCloses(self.press)
	-- The gap below a row, and a key cap outside it, belong to it: no click falls through to the world.
	local m = self.skin.metrics
	row:SetHitRectInsets(key and m.keyOutside and -m.keySpace or 0, 0, 0, -m.rowGap)
	row.height = row:Fit(m.rowWidth)
	if row ~= self.selected then row:SetSelected(false) end
	row:EnableMouse(self:PointerTakesMouse())
	self:Put(row, left, top)
	return row
end

-- Tabs in a line from `left`, the gear above the rows' right edge; returns the depth below them.
function View:AddTabs(top, left)
	local m = self.skin.metrics
	local counts = ns.Groups.Counts(self.entries or {})
	local x = left
	for _, tab in ipairs(ns.Groups.TABS) do
		local b = self.tabs[tab.key]
		b:Set(tab.label, counts[tab.key], self.tab == tab.key)
		self:Put(b, x, top + (m.tabHeight - b:GetHeight()) / 2)
		x = x + b:GetWidth() + m.tabGap
	end
	self.gear:EnableMouse(not self.closing)
	self:Put(self.gear, left + m.rowWidth - m.gearSize - 2, top + (m.tabHeight - m.gearSize) / 2)
	return top + m.tabHeight + m.tabsGap
end

-- Rows and tabs take the mouse only in free mode, and not while the list fades out.
function View:PointerTakesMouse()
	return not self.closing and self.mode ~= "slide"
end

function View:Layout()
	local kept, keptIndex = self.selected, nil
	local keptID = kept and kept.entry.itemID -- the row gets its new entry below
	for i = 1, self.used do
		if self.rows[i] == kept then keptIndex = i end
	end
	self.used, self.placed = 0, {}
	self.empty:Hide()

	local entries = self.entries or {}
	local m = self.skin.metrics
	local label = self.category and self.category.label or "items"
	if self.panel then
		self.panel:SetTitle(label)
		self.panel:Show()
	end
	-- Room on the left for key caps outside the rows; the title line above the tabs.
	local left = m.inset + (m.keyOutside and m.keySpace or 0)
	local depth = self:AddTabs(m.inset + m.titleHeight, left)
	local first
	for i, entry in ipairs(ns.Groups.Filter(entries, self.tab)) do
		local row = self:AddRow(entry, left, depth, i <= MAX_KEYS and tostring(i) or nil)
		first = first or row
		depth = depth + row.height + m.rowGap
	end
	if not first then
		self.empty:SetText(#entries == 0 and "No " .. label or "Nothing here")
		self:Put(self.empty, left + 4, depth + 4)
		depth = depth + 24
	end
	for i = self.used + 1, #self.rows do self.rows[i]:Hide() end

	self.frame:SetSize(left + m.rowWidth + m.inset, depth + m.inset)
	-- The cursor goes over the first row's icon, at its middle.
	self.anchorLeft = left
	self.anchorDepth = first and (first.top + first:GetHeight() / 2) or depth / 2
	self:PlaceAll(self.anim and self.anim.k or 1)
	self:BindKeys()
	for _, b in pairs(self.tabs) do b:EnableMouse(self:PointerTakesMouse()) end
	self:KeepSelection(kept, keptIndex, keptID)
end

-- After a refresh while open, light what a click should use. Free mode: the same row frame, as it is
-- still under the mouse (the client sends leave and enter itself). Slide mode: the same item, with the
-- mouse travel shifted to point at it; when the item is gone, the row the travel points at.
function View:KeepSelection(kept, keptIndex, keptID)
	if not keptIndex then return self:Select(nil) end
	if self.mode ~= "slide" then return self:Select(keptIndex <= self.used and kept or nil) end
	for i = 1, self.used do
		if self.rows[i].entry.itemID == keptID then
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
	self.tab = key
	self:Layout()
	-- Slide mode: a new tab starts again from its first row.
	if self.mode == "slide" and self:IsShown() then self:StartSlide() end
end

-- Mouse wheel: up goes left, down goes right, round the ends.
function View:CycleTab(delta)
	local tabs = ns.Groups.TABS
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
	if press then pick:RegisterForClicks("LeftButtonUp", "RightButtonUp") else pick:RegisterForClicks("LeftButtonUp") end
	pick:SetAttribute("type1", slide and "item" or nil)
end

-- Open on All, placed by Options "openAt", or next to opts.anchor (an action bar button, see
-- ActionBar.Anchor). opts.press: stay open as in press mode. Does nothing while already open.
function View:Show(opts)
	if self:IsShown() then return end
	opts = opts or {}
	self.anchor = opts.anchor
	self.tab = "all"
	self:UseSkin(ns.Skins.ForStyle(ns.Options.Get("style")))
	self.mode = ns.Options.Get("selectMode")
	self.slideStep = ns.Options.Get("slideStep")
	self.press = opts.press or ns.Options.Get("keyMode") == "press"
	self.animate = ns.Options.Get("animate")
	self.closing = false
	if not self.animate then self.anim = nil end
	self:Select(nil)
	self:SetUpPick()
	self.frame:Show()
	self:Layout()
	if self.mode == "slide" then self:StartSlide() end
	if self.anchor then self:PlaceBeside(self.anchor) else self:Place(ns.Options.Get("openAt") == "fixed") end
	self:SetClickable(true)
	if self.animate then self:Animate(false) else self.frame:SetAlpha(1) end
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
	return left, top
end

local BESIDE_GAP = 6 -- between the list and an action bar

function View:PlaceBeside(anchor)
	local left, top = ns.ListLayout.Beside(anchor, self.frame:GetWidth(), self.frame:GetHeight(), BESIDE_GAP,
		UIParent:GetWidth(), UIParent:GetHeight())
	self.frame:ClearAllPoints()
	self.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

-- Show as a still picture at the fixed position: no animation, no clicks, no keys (Edit Mode).
-- Returns its top-left corner, as Place.
function View:ShowPreview()
	self.preview, self.tab, self.mode, self.press, self.closing, self.anchor = true, "all", "free", false, false, nil
	self:UseSkin(ns.Skins.ForStyle(ns.Options.Get("style")))
	self:SetUpPick()
	self.frame:SetAlpha(1)
	self.frame:Show()
	self:Layout()
	local left, top = self:Place(true)
	self:SetClickable(false)
	return left, top
end

-- Fade out, then hide; nothing takes clicks or keys while it fades. With Options "animate" off,
-- hide at once.
function View:Hide()
	if not self.frame:IsShown() or self.closing then return end
	if not self.animate then return self:HideNow() end
	self.closing = true
	self:SetClickable(false)
	ClearOverrideBindings(self.frame)
	self:Animate(true)
end

-- Hide at once, with no animation (before combat starts).
function View:HideNow()
	self.anim, self.closing = nil, false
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
	-- After a refresh the same row can hold another item.
	local item = row and "item:" .. row.entry.itemID or nil
	if item ~= self.pickItem then
		self.pickItem = item
		self.pick:SetAttribute("item", item)
	end
end
