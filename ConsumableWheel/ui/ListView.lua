-- List of entries that opens with its first row under the cursor: the strongest item is the quickest
-- pick, and the rest follow below. All / Food / Drink tabs sit above the rows and filter on hover
-- (or click); the mouse wheel over the rows changes tab. Every open starts on All. Keys 1-9 use a
-- row while the list is open; each row shows its key on a cap to its left. Fades and unfolds in and
-- out. Open and render only out of combat (rows are secure buttons, see ListRow).
--
-- View: { Render(entries, category), Show(), Hide(), HideNow(), IsShown(): boolean }
local _, ns = ...

local ListView = {}
ns.ListView = ListView

local GAP = 2 -- between rows
local CURSOR_INSET = 18 -- the cursor opens this far from the first row's left edge, over the icon
local WIDTH = 250 -- row width
local TAB_GAP = 2
local INTRO, OUTRO = 0.2, 0.13 -- seconds
local FOLD = 0.25 -- rows start this share closer to the top and unfold down
local MAX_KEYS = 9

local View = {}

-- onUse: called after the player uses a row (click or key).
function ListView.New(onUse)
	local frame = CreateFrame("Frame", "ConsumableWheelList", UIParent)
	frame:SetFrameStrata("DIALOG")
	frame:EnableMouse(false)
	frame:Hide()

	local view = { frame = frame, rows = {}, used = 0, placed = {}, tab = "all" }
	for k, v in pairs(View) do view[k] = v end

	view.handlers = {
		OnUse = function() onUse() end,
		OnEnter = function(row) view:Select(row) end,
		-- The released row stays lit while the list fades out.
		OnLeave = function(row)
			if not view.closing and view.selected == row then view:Select(nil) end
		end,
		OnMouseWheel = function(_, delta) view:CycleTab(delta) end,
	}

	view.tabs = {}
	for _, tab in ipairs(ns.Groups.TABS) do
		local function choose() view:SetTab(tab.key) end
		view.tabs[tab.key] = ns.Chrome.Tab(frame, choose, choose)
	end

	view.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")

	frame:SetScript("OnUpdate", function() view:OnUpdate() end)
	return view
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
		row = ns.ListRow.New(self.frame, "ConsumableWheelRow" .. self.used, self.handlers)
		row:EnableMouseWheel(true)
		self.rows[self.used] = row
	end
	row:SetEntry(entry, key)
	-- The gap below a row, and its key cap, belong to it: no click falls through to the world.
	row:SetHitRectInsets(key and -ns.ListRow.KEY_SPACE or 0, 0, 0, -GAP)
	row.height = row:Fit(WIDTH)
	row:SetSelected(false)
	row:EnableMouse(not self.closing)
	self:Put(row, left, top)
	return row
end

-- Tabs in a line from `left`; returns the depth below them.
function View:AddTabs(top, left)
	local counts = ns.Groups.Counts(self.entries or {})
	for _, tab in ipairs(ns.Groups.TABS) do
		local b = self.tabs[tab.key]
		b:Set(tab.label, counts[tab.key], self.tab == tab.key)
		self:Put(b, left, top)
		left = left + b:GetWidth() + TAB_GAP
	end
	return top + ns.Chrome.TAB_HEIGHT + 3
end

function View:Layout()
	self:Select(nil)
	self.used, self.placed = 0, {}
	self.empty:Hide()

	local entries = self.entries or {}
	-- Room on the left for the key caps.
	local left = ns.ListRow.KEY_SPACE
	local depth = self:AddTabs(0, left)
	local first
	for i, entry in ipairs(ns.Groups.Filter(entries, self.tab)) do
		local row = self:AddRow(entry, left, depth, i <= MAX_KEYS and tostring(i) or nil)
		first = first or row
		depth = depth + row.height + GAP
	end
	if not first then
		self.empty:SetText(#entries == 0 and "No " .. (self.category and self.category.label or "items") or "Nothing here")
		self:Put(self.empty, left + 4, depth + 4)
		depth = depth + 24
	end
	for i = self.used + 1, #self.rows do self.rows[i]:Hide() end

	self.frame:SetSize(left + WIDTH, depth)
	-- The cursor goes over the first row's icon, at its middle.
	self.anchorLeft = left
	self.anchorDepth = first and (first.top + first:GetHeight() / 2) or depth / 2
	self:PlaceAll(self.anim and self.anim.k or 1)
	self:BindKeys()
end

-- k: 0..1, how far the list has unfolded from the top.
function View:PlaceAll(k)
	local scale = 1 - FOLD * (1 - k)
	for _, region in ipairs(self.placed) do
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", self.frame, "TOPLEFT", region.left, -region.top * scale)
	end
end

function View:SetTab(key)
	if self.tab == key then return end
	self.tab = key
	self:Layout()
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

-- Keys 1-9 click the rows while the list is open.
function View:BindKeys()
	ClearOverrideBindings(self.frame)
	if not self:IsShown() then return end
	for i = 1, math.min(self.used, MAX_KEYS) do
		SetOverrideBindingClick(self.frame, true, tostring(i), self.rows[i]:GetName(), "LeftButton")
	end
end

-- Open on All with the first row under the cursor. Does nothing while already open.
function View:Show()
	if self:IsShown() then return end
	self.tab = "all"
	self.closing = false
	self.frame:Show()
	self:Layout()
	local scale = UIParent:GetEffectiveScale()
	local x, y = GetCursorPosition()
	local left, top = ns.ListLayout.Place(x / scale, y / scale, self.frame:GetWidth(), self.frame:GetHeight(),
		self.anchorDepth * 2, self.anchorLeft + CURSOR_INSET, UIParent:GetWidth(), UIParent:GetHeight())
	self.frame:ClearAllPoints()
	self.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	self:SetClickable(true)
	self:Animate(false)
end

-- Fade out, then hide. Nothing takes clicks or keys while it fades.
function View:Hide()
	if not self.frame:IsShown() or self.closing then return end
	self.closing = true
	self:SetClickable(false)
	ClearOverrideBindings(self.frame)
	self:Animate(true)
end

-- Hide at once, with no animation (before combat starts).
function View:HideNow()
	self.anim, self.closing = nil, false
	ClearOverrideBindings(self.frame)
	self:Select(nil)
	self.frame:Hide()
end

function View:SetClickable(clickable)
	for _, row in ipairs(self.rows) do row:EnableMouse(clickable) end
	for _, b in pairs(self.tabs) do b:EnableMouse(clickable) end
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

-- Light `row`; nil lights none.
function View:Select(row)
	if row == self.selected then return end
	if self.selected then self.selected:SetSelected(false) end
	self.selected = row
	if row then row:SetSelected(true) end
end
