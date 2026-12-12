local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

describe("EditModeAnchor", function()
	local ns, callbacks

	before_each(function()
		FakeUI.Install()
		callbacks = {}
		EventRegistry = { RegisterCallback = function(_, event, fn) callbacks[event] = fn end }
		ns = Addon.Load({ "core/Options.lua", "ui/Chrome.lua", "ui/EditModeAnchor.lua" })
		ns.Options.Init({ openAt = "fixed" })
		ns.EditModeAnchor.Register()
	end)

	after_each(function()
		FakeUI.Uninstall()
		EventRegistry = nil
	end)

	local function Box() return ns.EditModeAnchor.box end

	it("shows a movable box at the saved position while Edit Mode is open", function()
		ns.Options.db.openX, ns.Options.db.openY = 40, -20
		callbacks["EditMode.Enter"]()
		assert.is_true(Box():IsOwnShown())
		assert.is_true(Box().movable)
		local p = Box().points[1]
		assert.equals("CENTER", p.point)
		assert.equals(40, p.x)
		assert.equals(-20, p.y)
		callbacks["EditMode.Exit"]()
		assert.is_false(Box():IsOwnShown())
	end)

	it("saves where it is dropped, as an offset from the screen centre", function()
		callbacks["EditMode.Enter"]()
		FakeUI.Run(Box(), "OnDragStart")
		Box().center = { 1920 / 2 - 250, 1080 / 2 + 120.4 }
		FakeUI.Run(Box(), "OnDragStop")
		assert.equals(-250, ns.Options.db.openX)
		assert.equals(120, ns.Options.db.openY)
	end)

	it("stays hidden in Edit Mode when the list opens at the mouse", function()
		ns.Options.db.openAt = "mouse"
		callbacks["EditMode.Enter"]()
		assert.is_false(Box():IsOwnShown())
	end)
end)
