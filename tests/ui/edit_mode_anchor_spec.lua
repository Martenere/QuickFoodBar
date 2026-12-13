local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

describe("EditModeAnchor", function()
	local ns, callbacks

	before_each(function()
		FakeUI.Install()
		callbacks = {}
		EventRegistry = { RegisterCallback = function(_, event, fn) callbacks[event] = fn end }
		ns = Addon.Load({ "core/Options.lua", "core/Groups.lua", "core/ListLayout.lua", "core/Tween.lua",
			"ui/Chrome.lua", "ui/RowButton.lua", "ui/skins/Skins.lua", "ui/skins/Neutral.lua", "ui/skins/Blizzlike.lua", "ui/skins/Hypermodern.lua", "ui/ListView.lua", "ui/EditModeAnchor.lua" })
		ns.Player = { FullColor = function(_, normal) return normal end }
		ns.Options.Init({ openAt = "fixed" })
		ns.EditModeAnchor.Register()
	end)

	after_each(function()
		FakeUI.Uninstall()
		EventRegistry = nil
	end)

	local function Box() return ns.EditModeAnchor.box end
	local function Preview() return ns.EditModeAnchor.preview end

	it("shows the list with the fixed samples under a movable box while Edit Mode is open", function()
		callbacks["EditMode.Enter"]()
		assert.is_true(Box():IsOwnShown())
		assert.is_true(Box().movable)
		assert.is_true(Preview().frame:IsOwnShown())
		local samples = ns.EditModeAnchor.SAMPLES
		assert.equals(#samples, Preview().used)
		assert.equals(samples[1].name, Preview().rows[1].Name:GetText())
		assert.equals(Preview().frame:GetWidth(), Box():GetWidth())
		local p = Preview().frame.points[1]
		assert.equals("CENTER", p.point)
		assert.is_true(p.relativeTo == Box())
		callbacks["EditMode.Exit"]()
		assert.is_false(Box():IsOwnShown())
		assert.is_false(Preview().frame:IsOwnShown())
	end)

	it("takes no clicks or keys, and does not touch the real list's frames", function()
		callbacks["EditMode.Enter"]()
		assert.is_false(Preview().rows[1]:IsMouseEnabled())
		assert.is_false(Preview().tabs.all:IsMouseEnabled())
		assert.same({}, FakeUI.bindings)
		assert.equals("ConsumableWheelPreviewNeutralRow1", Preview().rows[1]:GetName())
		assert.is_true(_G.ConsumableWheelPreviewNeutralRow1 == Preview().rows[1])
	end)

	it("saves how far the box was dragged", function()
		ns.Options.db.openX, ns.Options.db.openY = 10, 0
		callbacks["EditMode.Enter"]()
		local x, y = Box():GetCenter()
		FakeUI.Run(Box(), "OnDragStart")
		Box().center = { x - 250, y + 120.4 }
		FakeUI.Run(Box(), "OnDragStop")
		assert.equals(-240, ns.Options.db.openX)
		assert.equals(120, ns.Options.db.openY)
	end)

	it("stays hidden in Edit Mode when the list opens at the mouse", function()
		ns.Options.db.openAt = "mouse"
		callbacks["EditMode.Enter"]()
		assert.is_false(Box():IsOwnShown())
		assert.is_false(Preview().frame:IsOwnShown())
	end)
end)
