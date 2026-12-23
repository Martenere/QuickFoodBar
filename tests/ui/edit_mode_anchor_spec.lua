local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

describe("EditModeAnchor", function()
	local ns, callbacks

	before_each(function()
		FakeUI.Install()
		callbacks = {}
		EventRegistry = { RegisterCallback = function(_, event, fn) callbacks[event] = fn end }
		ns = Addon.Load(Addon.WithEffects({ "Options", "Groups", "ListLayout", "Tween",
			"Chrome", "RowButton", "Skins", "Neutral", "Blizzlike", "Hypermodern", "ListView", "EditModeAnchor" }))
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
		assert.equals("QuickFoodBarPreviewNeutralRow1", Preview().rows[1]:GetName())
		assert.is_true(_G.QuickFoodBarPreviewNeutralRow1 == Preview().rows[1])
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

	-- The preview is a second full list: it is built only when Edit Mode needs it, not at login.
	it("stays hidden in Edit Mode when the list opens at the mouse, and is not even built", function()
		ns.Options.db.openAt = "mouse"
		callbacks["EditMode.Enter"]()
		callbacks["EditMode.Exit"]()
		for _, frame in ipairs(FakeUI.frames) do
			assert.is_falsy(frame.name and frame.name:find("^QuickFoodBarPreview"), "built " .. tostring(frame.name))
			assert.is_falsy(frame.name == "QuickFoodBarEditModeBox", "built the Edit Mode box")
		end
	end)

	it("shows again on a later Edit Mode visit once the list opens at a fixed position", function()
		ns.Options.db.openAt = "mouse"
		callbacks["EditMode.Enter"]()
		callbacks["EditMode.Exit"]()
		ns.Options.db.openAt = "fixed"
		callbacks["EditMode.Enter"]()
		assert.is_true(Box():IsOwnShown())
		assert.is_true(Preview().frame:IsOwnShown())
	end)
end)
