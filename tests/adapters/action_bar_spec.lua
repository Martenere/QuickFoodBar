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
		ActionBar = Addon.Load({ "adapters/ActionBar.lua" }).ActionBar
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
		macros.ConsumableWheel = 121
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
		macros.ConsumableWheel = 121
		Button("ActionButton1", 1, 100, 20)
		local hovered = Button("MultiBarBottomLeftButton5", 29, 700, 70)
		hovered.mouseOver = true
		actions[1], actions[29] = 121, 121
		assert.is_true(ActionBar.Anchor().frame == hovered)
	end)

	it("finds nothing when the macro is on no Blizzard button", function()
		assert.is_nil(ActionBar.Anchor())
		macros.ConsumableWheel = 121
		assert.is_nil(ActionBar.Anchor())
	end)
end)
