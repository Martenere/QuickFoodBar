local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

describe("ActionBar", function()
	local ActionBar, macros, picked, actions

	before_each(function()
		FakeUI.Install()
		macros, picked, actions = {}, nil, {}
		InCombatLockdown = function() return false end
		GetMacroIndexByName = function(name) return macros[name] or 0 end
		CreateMacro = function(name) macros[name] = 121; return 121 end
		PickupMacro = function(index) picked = index end
		GetActionInfo = function(slot) return actions[slot] and "macro", actions[slot] end
		ActionBar = Addon.Load({ "ActionBar" }).ActionBar
	end)

	after_each(function()
		FakeUI.Uninstall()
		InCombatLockdown, GetMacroIndexByName, CreateMacro, PickupMacro, GetActionInfo = nil, nil, nil, nil, nil
		for i = 1, 12 do _G["ActionButton" .. i], _G["MultiBarBottomLeftButton" .. i] = nil, nil end
	end)

	local function Button(name, slot, left, bottom, parent)
		local b = CreateFrame("Button", name, parent or UIParent)
		b.action = slot
		b.GetLeft = function() return left end
		b.GetRight = function() return left + 40 end
		b.GetBottom = function() return bottom end
		b.GetTop = function() return bottom + 40 end
		b.IsVisible = function() return true end
		return b
	end

	it("makes the macro once and puts it on the cursor", function()
		assert.is_true(ActionBar.PickUpMacro())
		assert.equals(121, picked)
		CreateMacro = function() error("made twice") end
		assert.is_true(ActionBar.PickUpMacro())
	end)

	it("says why when there is no free macro slot, or in combat", function()
		CreateMacro = function() error("full") end
		local ok, reason = ActionBar.PickUpMacro()
		assert.is_false(ok)
		assert.truthy(reason:find("slot", 1, true))
		InCombatLockdown = function() return true end
		ok, reason = ActionBar.PickUpMacro()
		assert.is_false(ok)
		assert.truthy(reason:find("combat", 1, true))
	end)

	it("finds the action button holding the macro, and the edges of its bar", function()
		macros.QuickFoodBar = 121
		local bar = CreateFrame("Frame", nil, UIParent)
		bar.GetLeft, bar.GetRight = function() return 500 end, function() return 1400 end
		bar.GetTop, bar.GetBottom = function() return 130 end, function() return 10 end
		Button("ActionButton3", 3, 600, 20, bar)
		actions[3] = 121
		local anchor = ActionBar.Anchor()
		assert.is_true(anchor.frame == ActionButton3)
		assert.equals(620, anchor.centerX)
		assert.equals(130, anchor.top)
		assert.equals(10, anchor.bottom)
	end)

	it("prefers the button under the mouse when the macro is on several", function()
		macros.QuickFoodBar = 121
		Button("ActionButton1", 1, 100, 20)
		local hovered = Button("MultiBarBottomLeftButton5", 29, 700, 70)
		hovered.mouseOver = true
		actions[1], actions[29] = 121, 121
		assert.is_true(ActionBar.Anchor().frame == hovered)
	end)

	it("finds nothing when the macro is on no Blizzard button", function()
		assert.is_nil(ActionBar.Anchor())
		macros.QuickFoodBar = 121
		assert.is_nil(ActionBar.Anchor())
	end)
end)

-- Bar addons hide Blizzard's buttons and make their own, under names of their own.
describe("ActionBar with any bar addon", function()
	local ActionBar, actions, walks

	before_each(function()
		FakeUI.Install()
		actions, walks = {}, 0
		GetMacroIndexByName = function() return 121 end
		GetActionInfo = function(slot) return actions[slot] and "macro", actions[slot] end
		local enumerate = EnumerateFrames
		EnumerateFrames = function(after)
			if after == nil then walks = walks + 1 end
			return enumerate(after)
		end
		ActionBar = Addon.Load({ "ActionBar" }).ActionBar
	end)

	after_each(function()
		FakeUI.Uninstall()
		GetMacroIndexByName, GetActionInfo, GetMouseFoci = nil, nil, nil
	end)

	-- A button with no known name; attrs are its secure attributes.
	local function Button(attrs, left, parent)
		local b = CreateFrame("CheckButton", nil, parent or UIParent)
		for k, v in pairs(attrs) do b:SetAttribute(k, v) end
		left = left or 600
		b.GetLeft, b.GetRight = function() return left end, function() return left + 40 end
		b.GetBottom, b.GetTop = function() return 20 end, function() return 60 end
		b.IsVisible = function() return true end
		return b
	end

	local function Others(n)
		for _ = 1, n do CreateFrame("Frame", nil, UIParent) end
	end

	it("finds a button by the slot in its action attribute, whatever its name", function()
		Others(5)
		local own = Button({ type = "action", action = 70 })
		own.action = 1 -- left on another slot: the attribute is what the click uses
		Others(5)
		actions[70] = 121
		assert.is_true(ActionBar.Anchor().frame == own)
	end)

	it("skips a hidden button holding the macro for the shown one", function()
		local hidden = Button({ type = "action" })
		hidden.action, hidden.IsVisible = 10, function() return false end
		local shown = Button({ type = "action", action = 10 }, 300)
		actions[10] = 121
		assert.is_true(ActionBar.Anchor().frame == shown)
	end)

	it("skips a button showing a spell, though an old action attribute is left on it", function()
		Button({ type = "spell", action = 70 })
		actions[70] = 121
		assert.is_nil(ActionBar.Anchor())
	end)

	it("follows a button to the slot it shows now", function()
		local button = Button({ type = "action", action = 1 })
		actions[70] = 121
		assert.is_nil(ActionBar.Anchor())
		button:SetAttribute("action", 70)
		assert.is_true(ActionBar.Anchor().frame == button)
	end)

	it("picks the same button each time when the macro is on several", function()
		local first = Button({ type = "action", action = 1 }, 100)
		Button({ type = "action", action = 61 }, 700)
		actions[1], actions[61] = 121, 121
		for _ = 1, 3 do assert.is_true(ActionBar.Anchor().frame == first) end
	end)

	it("takes the button under the mouse, and ignores a forbidden frame there", function()
		local clicked = Button({ type = "action", action = 7 })
		local forbidden = { IsForbidden = function() return true end,
			GetAttribute = function() error("forbidden") end, IsVisible = function() error("forbidden") end }
		GetMouseFoci = function() return { forbidden, clicked } end
		actions[7] = 121
		assert.is_true(ActionBar.Anchor().frame == clicked)
	end)

	it("uses the bar's edges, but not a parent that fills the screen", function()
		local screen = CreateFrame("Frame", nil, UIParent)
		screen.GetLeft, screen.GetRight = function() return 0 end, function() return UIParent:GetWidth() end
		screen.GetBottom, screen.GetTop = function() return 0 end, function() return UIParent:GetHeight() end
		Button({ type = "action", action = 7 }, 600, screen)
		actions[7] = 121
		local anchor = ActionBar.Anchor()
		assert.is_true(anchor.top < UIParent:GetHeight())
		assert.is_true(anchor.bottom > 0)
	end)

	it("warms up in small steps", function()
		Others(ActionBar.SLICE * 2)
		local steps = 0
		local after = C_Timer.After
		C_Timer.After = function(s, fn)
			steps = steps + 1
			after(s, fn)
		end
		ActionBar.Warm()
		assert.is_true(steps > 2)
		assert.equals(1, walks)
	end)

	it("finds a bar made after the warm-up without walking all frames again", function()
		Others(3)
		ActionBar.Warm()
		local late = Button({ type = "action", action = 145 })
		actions[145] = 121
		assert.is_true(ActionBar.Anchor().frame == late)
		assert.equals(1, walks)
	end)

	it("walks all frames again only when a slot holds the macro, and not again soon", function()
		Others(1)
		ActionBar.Warm()
		assert.is_nil(ActionBar.Anchor()) -- the macro is on no slot
		assert.equals(1, walks)
		actions[145] = 121 -- on a slot, but on no button that is shown
		assert.is_nil(ActionBar.Anchor())
		assert.is_nil(ActionBar.Anchor())
		assert.equals(2, walks)
		FakeUI.SetTime(ActionBar.MISS_WAIT + 1)
		assert.is_nil(ActionBar.Anchor())
		assert.equals(3, walks)
	end)

	it("walks past a frame that errors, and finds the button after it", function()
		local odd = CreateFrame("Frame", nil, UIParent)
		odd.GetAttribute = function() error("odd frame") end
		local own = Button({ type = "action", action = 70 })
		actions[70] = 121
		ActionBar.Warm()
		assert.is_true(ActionBar.Anchor().frame == own)
	end)

	-- A bar of `cols` x `rows` buttons of 40, the macro's button in its first cell.
	local previous
	local function OnBar(cols, rows)
		if previous then previous.IsVisible = function() return false end end
		local bar = CreateFrame("Frame", nil, UIParent)
		bar.GetLeft, bar.GetRight = function() return 1500 end, function() return 1500 + cols * 40 end
		bar.GetBottom, bar.GetTop = function() return 300 end, function() return 300 + rows * 40 end
		local b = Button({ type = "action", action = 7 }, 1500, bar)
		previous = b
		b.GetBottom, b.GetTop = function() return 300 + (rows - 1) * 40 end, function() return 300 + rows * 40 end
		actions[7] = 121
		return ActionBar.Anchor(), bar
	end

	it("gives the edges of the bar of any shape, and the button's middle", function()
		for _, shape in ipairs({ { 1, 12 }, { 2, 6 }, { 12, 1 }, { 6, 2 }, { 3, 4 } }) do
			local anchor, bar = OnBar(shape[1], shape[2])
			local name = shape[1] .. "x" .. shape[2]
			assert.equals(bar:GetLeft(), anchor.left, name)
			assert.equals(bar:GetRight(), anchor.right, name)
			assert.equals(bar:GetTop(), anchor.top, name)
			assert.equals(bar:GetBottom(), anchor.bottom, name)
			assert.is_true(anchor.centerY < bar:GetTop() and anchor.centerY > bar:GetTop() - 40, name)
		end
	end)

	it("skips a parent that does not enclose the button, and takes the bar above it", function()
		local bar = CreateFrame("Frame", nil, UIParent)
		bar.GetLeft, bar.GetRight = function() return 1500 end, function() return 1540 end
		bar.GetBottom, bar.GetTop = function() return 0 end, function() return 480 end
		local header = CreateFrame("Frame", nil, bar)
		header.GetLeft, header.GetRight = function() return 100 end, function() return 300 end
		header.GetBottom, header.GetTop = function() return 900 end, function() return 940 end
		Button({ type = "action", action = 7 }, 1500, header)
		actions[7] = 121
		local anchor = ActionBar.Anchor()
		assert.equals(bar:GetLeft(), anchor.left)
		assert.equals(bar:GetRight(), anchor.right)
		assert.equals(bar:GetTop(), anchor.top)
		assert.equals(bar:GetBottom(), anchor.bottom)
	end)

	it("takes the bar when its button is drawn a little past the bar's edge", function()
		local bar = CreateFrame("Frame", nil, UIParent)
		local b = Button({ type = "action", action = 7 }, 600, bar)
		local buttonTop = b:GetTop()
		bar.GetLeft, bar.GetRight = function() return 400 end, function() return 900 end
		bar.GetBottom, bar.GetTop = function() return 0 end, function() return buttonTop - 3 end
		actions[7] = 121
		local anchor = ActionBar.Anchor()
		assert.equals(bar:GetLeft(), anchor.left)
		assert.equals(bar:GetRight(), anchor.right)
		assert.equals(bar:GetTop(), anchor.top)
	end)

	it("takes the bar around a wrapper frame of the button's own size", function()
		local bar = CreateFrame("Frame", nil, UIParent)
		bar.GetLeft, bar.GetRight = function() return 1500 end, function() return 1545 end
		bar.GetBottom, bar.GetTop = function() return 100 end, function() return 640 end
		local wrapper = CreateFrame("Frame", nil, bar)
		wrapper.GetLeft, wrapper.GetRight = function() return 1500 end, function() return 1545 end
		wrapper.GetBottom, wrapper.GetTop = function() return 595 end, function() return 640.5 end
		local b = Button({ type = "action", action = 7 }, 1500, wrapper)
		b.GetBottom, b.GetTop = function() return 595 end, function() return 640 end
		actions[7] = 121
		local anchor = ActionBar.Anchor()
		assert.equals(bar:GetTop(), anchor.top)
		assert.equals(bar:GetBottom(), anchor.bottom)
	end)
end)
