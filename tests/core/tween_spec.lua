local Addon = require("tests.helpers.addon")

describe("Tween", function()
	local Tween = Addon.Load({ "core/Tween.lua" }).Tween

	it("clamps progress to 0..1", function()
		assert.equals(0, Tween.Progress(10, 9, 0.2))
		assert.near(0.5, Tween.Progress(10, 10.1, 0.2), 1e-9)
		assert.equals(1, Tween.Progress(10, 11, 0.2))
	end)

	it("eases from 0 to 1 through 0.5", function()
		assert.equals(0, Tween.Ease(0))
		assert.equals(0.5, Tween.Ease(0.5))
		assert.equals(1, Tween.Ease(1))
	end)
end)
