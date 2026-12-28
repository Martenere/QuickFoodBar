-- Fake WoW frame API for UI specs: frames, textures, font strings, cursor, time and events.
-- Records what the code asks for (points, shown state, attributes, colours) so tests can read it back.
--
-- FakeUI.Install({ cursor = { 500, 600 }, time = 0, pixels = { 1920, 1080 } })
--   pixels: the screen in physical pixels. The client counts 768 units up it at scale 1, so the
--   default, 768 pixels high, gives one pixel per unit. FakeUI.pixels changes it later.
-- FakeUI.Fire(event, ...)   -- send an event to every frame that registered it
-- FakeUI.SetTime(t)         -- move GetTime()
-- FakeUI.bindings            -- override key bindings: key -> button name
-- FakeUI.Click(button, mouseButton) -- a click on a secure button; FakeUI.uses lists what it used
local FakeUI = {}

local FONT_SIZE, CHAR_WIDTH, LINE_HEIGHT = 10, 5, 12

local Region = {}
Region.__index = Region

local function New(kind, parent)
	return setmetatable({ kind = kind, parent = parent, shown = true, alpha = 1, points = {}, width = 0, height = 0 }, Region)
end

function Region:GetParent() return self.parent end
function Region:Show()
	local was = self.shown
	self.shown = true
	if not was and self.scripts and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Region:Hide()
	local was = self.shown
	self.shown = false
	if was and self.scripts and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Region:SetShown(shown) self.shown = shown and true or false end
-- Visible only when it and all its parents are shown.
function Region:IsShown()
	local r = self
	while r do
		if not r.shown then return false end
		r = r.parent
	end
	return true
end
function Region:IsOwnShown() return self.shown end
function Region:SetAlpha(a) self.alpha = a end
function Region:GetAlpha() return self.alpha end
function Region:ClearAllPoints() self.points = {} end
function Region:SetPoint(point, relativeTo, relativePoint, x, y)
	if type(relativeTo) == "number" then relativeTo, relativePoint, x, y = nil, nil, relativeTo, relativePoint end
	table.insert(self.points, { point = point, relativeTo = relativeTo, relativePoint = relativePoint, x = x or 0, y = y or 0 })
end
function Region:SetAllPoints() end
function Region:SetSize(w, h) self.width, self.height = w, h end
function Region:SetWidth(w) self.width = w end
function Region:SetHeight(h) self.height = h end
function Region:GetWidth() return self.width end
-- Screen positions are not modelled: a region is nowhere until the client lays it out, or the test
-- sets region.screen = { left, top } (in the region's own units, from the screen's bottom left).
function Region:GetLeft() return self.screen and self.screen[1] end
function Region:GetTop() return self.screen and self.screen[2] end
function Region:GetHeight() return self.height end
function Region:SetScale(scale) self.scale = scale end
function Region:GetScale() return self.scale or 1 end
function Region:SetIgnoreParentScale(ignore) self.ignoreParentScale = ignore end
function Region:GetEffectiveScale()
	local parent = not self.ignoreParentScale and self.parent
	return self:GetScale() * (parent and parent:GetEffectiveScale() or 1)
end

-- Textures
function Region:SetTexture(t) self.texture = t end
function Region:SetColorTexture(...) self.colorTexture = { ... } end
function Region:SetGradient(orientation, from, to) self.gradient = { orientation, from, to } end
function Region:SetTexCoord(...) end
function Region:SetTextureSliceMargins(...) self.sliceMargins = { ... } end
function Region:SetTextureSliceMode(mode) self.sliceMode = mode end
function Region:SetSnapToPixelGrid(snap) self.snapToPixelGrid = snap end
function Region:SetTexelSnappingBias(bias) self.texelSnappingBias = bias end

-- Font strings: text width CHAR_WIDTH per character; wraps to `width` when word wrap is on.
function Region:SetText(text) self.text = text end
function Region:GetText() return self.text end
function Region:SetTextColor(r, g, b) self.textColor = { r, g, b } end
function Region:SetJustifyH() end
function Region:SetJustifyV() end
function Region:SetShadowOffset(x, y) self.shadow = { x, y } end
function Region:SetShadowColor(...) self.shadowColor = { ... } end
function Region:SetFont(font, size, flags) self.font = { font, size, flags } end
function Region:SetWordWrap(wrap) self.wrap = wrap end
function Region:SetMaxLines(n) self.maxLines = n end
function Region:GetFont() return "font", FONT_SIZE end
function Region:GetUnboundedStringWidth() return #(self.text or "") * CHAR_WIDTH end
function Region:GetStringWidth() return math.min(self:GetUnboundedStringWidth(), self.width > 0 and self.width or math.huge) end
function Region:GetStringHeight()
	if (self.text or "") == "" then return 0 end
	if not self.wrap or self.width == 0 then return LINE_HEIGHT end
	return math.ceil(self:GetUnboundedStringWidth() / self.width) * LINE_HEIGHT
end

-- Frames
function Region:CreateTexture() return New("Texture", self) end
function Region:CreateFontString() return New("FontString", self) end
function Region:SetFrameStrata(s) self.strata = s end
function Region:EnableMouse(enabled) self.mouse = enabled end
function Region:IsMouseEnabled() return self.mouse end
function Region:SetScript(name, fn) self.scripts = self.scripts or {}; self.scripts[name] = fn end
function Region:HookScript(name, fn)
	local old = self:GetScript(name)
	self:SetScript(name, function(...)
		if old then old(...) end
		fn(...)
	end)
end
function Region:GetScript(name) return self.scripts and self.scripts[name] end
function Region:RegisterEvent(event) self.events = self.events or {}; self.events[event] = true end
function Region:UnregisterEvent(event) if self.events then self.events[event] = nil end end
function Region:UnregisterAllEvents() self.events = nil end
function Region:IsEventRegistered(event) return self.events ~= nil and self.events[event] == true end
function Region:IsMouseOver() return self.mouseOver or false end
-- Edit boxes and scroll frames
function Region:SetMultiLine() end
function Region:SetChecked(c) self.checked = c and true or false end
function Region:GetChecked() return self.checked or false end
function Region:SetAutoFocus() end
function Region:SetFontObject() end
function Region:SetScrollChild(child) self.scrollChild = child end
function Region:SetFocus() self.focused = true end
function Region:HighlightText() self.highlighted = true end
function Region:RegisterForClicks(...) self.clicks = { ... } end
function Region:SetAttribute(k, v) self.attributes = self.attributes or {}; self.attributes[k] = v end
function Region:GetAttribute(k) return self.attributes and self.attributes[k] end
function Region:SetHitRectInsets(l, r, t, b) self.hitInsets = { l, r, t, b } end
function Region:GetName() return self.name end
function Region:SetFrameLevel(level) self.level = level end
function Region:GetFrameLevel() return self.level or 1 end
function Region:SetDesaturated(d) self.desaturated = d end
function Region:SetBlendMode(mode) self.blend = mode end
function Region:SetMask(mask) self.mask = mask end
function Region:CreateMaskTexture() return New("MaskTexture", self) end
function Region:AddMaskTexture(mask) self.masks = self.masks or {}; table.insert(self.masks, mask) end
function Region:SetBackdrop(b) self.backdrop = b end
function Region:SetBackdropColor(...) self.backdropColor = { ... } end
function Region:SetBackdropBorderColor(...) self.backdropBorderColor = { ... } end
function Region:SetAtlas(atlas) self.atlas = atlas end
function Region:SetMovable(m) self.movable = m end
function Region:SetClampedToScreen(c) self.clamped = c end
function Region:RegisterForDrag(...) self.drag = { ... } end
function Region:StartMoving() self.moving = true end
function Region:StopMovingOrSizing() self.moving = false end
-- Centre: from a CENTER point on UIParent when set, else the test sets region.center.
function Region:GetCenter()
	if self.center then return self.center[1], self.center[2] end
	if self == UIParent then return self.width / 2, self.height / 2 end
	local p = self.points[1]
	if p and p.point == "CENTER" and p.relativePoint == "BOTTOMLEFT" then return p.x, p.y end
	if p and p.point == "CENTER" then return UIParent.width / 2 + p.x, UIParent.height / 2 + p.y end
end
function Region:SetVertexColor(...) self.vertexColor = { ... } end
function Region:LockHighlight() self.highlightLocked = true end
function Region:UnlockHighlight() self.highlightLocked = false end
function Region:EnableMouseWheel(enabled) self.mouseWheel = enabled end
-- Game tooltips: `item` is the item shown, `itemSets` how often one was set.
function Region:SetOwner(owner, anchor) self.owner, self.anchor, self.item = owner, anchor, nil end
function Region:GetOwner() return self.owner end
function Region:SetItemByID(itemID) self.item, self.itemSets = itemID, (self.itemSets or 0) + 1 end

-- Run a script the way the client would, e.g. FakeUI.Run(row, "OnEnter").
function FakeUI.Run(region, name, ...)
	local fn = region:GetScript(name)
	if fn then fn(region, ...) end
end

-- A click with `mouseButton` (default "LeftButton") as the client's secure code handles it: a button
-- registered for it does what its attributes say, then runs PostClick. An item use is added to
-- FakeUI.uses as { item, slot }: `slot` is the button's "target-slot" (the inventory slot the item
-- is applied to), whatever item it was set for.
function FakeUI.Click(button, mouseButton)
	mouseButton = mouseButton or "LeftButton"
	local registered = false
	for _, click in ipairs(button.clicks or { "LeftButtonUp" }) do registered = registered or click == mouseButton .. "Up" end
	if not registered then return end
	local suffix = mouseButton == "RightButton" and "2" or "1"
	if (button:GetAttribute("type" .. suffix) or button:GetAttribute("type")) == "item" then
		table.insert(FakeUI.uses, { item = button:GetAttribute("item"), slot = button:GetAttribute("target-slot") })
	end
	FakeUI.Run(button, "PostClick", mouseButton)
end

function FakeUI.Install(world)
	world = world or {}
	local frames = {}
	FakeUI.frames = frames
	FakeUI.uses = {}
	FakeUI.cursor = world.cursor or { 500, 600 }
	FakeUI.time = world.time or 0

	CreateFrame = function(kind, name, parent, template)
		local frame = New(kind, parent)
		frame.name, frame.template = name, template
		table.insert(frames, frame)
		if name then _G[name] = frame end
		return frame
	end
	UIParent = New("Frame")
	UIParent.width, UIParent.height = world.screen and world.screen[1] or 1920, world.screen and world.screen[2] or 1080
	-- The client's walk over all frames: nil gives the first, a frame the one made after it.
	EnumerateFrames = function(after)
		if after == nil then return frames[1] end
		for i, frame in ipairs(frames) do
			if frame == after then return frames[i + 1] end
		end
	end
	CreateColor = function(r, g, b, a)
		return { r = r, g = g, b = b, a = a, GetRGB = function(c) return c.r, c.g, c.b end,
			SetRGBA = function(c, r2, g2, b2, a2) c.r, c.g, c.b, c.a = r2, g2, b2, a2 end }
	end
	GetCursorPosition = function() return FakeUI.cursor[1], FakeUI.cursor[2] end
	FakeUI.pixels = world.pixels or { 1366, 768 }
	GetPhysicalScreenSize = function() return FakeUI.pixels[1], FakeUI.pixels[2] end
	FakeUI.hadEnum = Enum
	Enum = Enum or {}
	Enum.UITextureSliceMode = { Stretched = 0, Tiled = 1 }
	GetTime = function() return FakeUI.time end
	FakeUI.printed = {}
	print = function(...) table.insert(FakeUI.printed, table.concat({ tostringall(...) }, " ")) end
	FakeUI.errors = {}
	geterrorhandler = function() return function(err) table.insert(FakeUI.errors, err) end end
	SlashCmdList = {}
	C_Timer = { After = function(_, fn) fn() end }
	UISpecialFrames = {}
	GetBuildInfo = function() return "1.60.1", "12345", "Dec 1 2026", 16001 end
	FakeUI.bindings = {}
	SetOverrideBindingClick = function(_, _, key, name) FakeUI.bindings[key] = name end
	ClearOverrideBindings = function() FakeUI.bindings = {} end
end

function tostringall(...)
	local out = {}
	for i = 1, select("#", ...) do out[i] = tostring((select(i, ...))) end
	return unpack(out)
end

function FakeUI.SetTime(t)
	FakeUI.time = t
end

-- Run OnUpdate on every frame that has one.
function FakeUI.Update()
	for _, frame in ipairs(FakeUI.frames) do FakeUI.Run(frame, "OnUpdate", 0) end
end

function FakeUI.Fire(event, ...)
	for _, frame in ipairs(FakeUI.frames) do
		if frame.events and frame.events[event] then FakeUI.Run(frame, "OnEvent", event, ...) end
	end
end

function FakeUI.Uninstall()
	CreateFrame, UIParent, CreateColor, GetCursorPosition, GetTime, EnumerateFrames = nil, nil, nil, nil, nil, nil
	geterrorhandler, SlashCmdList, UISpecialFrames, GetBuildInfo, C_Timer = nil, nil, nil, nil, nil
	SetOverrideBindingClick, ClearOverrideBindings, GetPhysicalScreenSize = nil, nil, nil
	if Enum then Enum.UITextureSliceMode = nil end
	if not FakeUI.hadEnum then Enum = nil end
	print = _G.realprint or print
end

_G.realprint = _G.realprint or print

return FakeUI
