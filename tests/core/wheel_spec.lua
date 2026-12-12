local Addon = require("tests.helpers.addon")

describe("Wheel", function()
	local Wheel = Addon.Load({ "core/Wheel.lua" }).Wheel

	describe("Radius", function()
		it("uses the minimum radius for few buttons", function()
			assert.equals(80, Wheel.Radius(3, 40, 8, 80))
		end)

		it("grows so many buttons do not overlap", function()
			local radius = Wheel.Radius(20, 40, 8, 80)
			assert.near(20 * 48 / (2 * math.pi), radius, 1e-9)
		end)
	end)

	describe("Layout", function()
		it("returns no positions for no slots", function()
			assert.same({}, Wheel.Layout(0, 100))
		end)

		it("puts the first slot at the top", function()
			local p = Wheel.Layout(4, 100)[1]
			assert.near(0, p.x, 1e-9)
			assert.near(100, p.y, 1e-9)
		end)

		it("goes clockwise", function()
			local p = Wheel.Layout(4, 100)
			assert.near(100, p[2].x, 1e-9) -- right
			assert.near(-100, p[3].y, 1e-9) -- bottom
			assert.near(-100, p[4].x, 1e-9) -- left
		end)

		it("puts every slot on the circle", function()
			for _, p in ipairs(Wheel.Layout(7, 50)) do
				assert.near(50, math.sqrt(p.x ^ 2 + p.y ^ 2), 1e-9)
			end
		end)
	end)
end)

describe("Wheel selection", function()
	local Wheel = Addon.Load({ "core/Wheel.lua" }).Wheel

	describe("Pick", function()
		it("selects nothing in the dead zone", function()
			assert.is_nil(Wheel.Pick(3, 4, 4, 5))
		end)

		it("selects nothing when there are no slots", function()
			assert.is_nil(Wheel.Pick(0, 100, 0, 5))
		end)

		it("selects the slot in the direction of the cursor", function()
			assert.equals(1, Wheel.Pick(0, 100, 4, 5)) -- up
			assert.equals(2, Wheel.Pick(100, 0, 4, 5)) -- right
			assert.equals(3, Wheel.Pick(0, -100, 4, 5)) -- down
			assert.equals(4, Wheel.Pick(-100, 0, 4, 5)) -- left
		end)

		it("gives each slot the wedge centered on it", function()
			-- 4 slots: slot 1 owns 45 degrees either side of up.
			assert.equals(1, Wheel.Pick(-99, 100, 4, 5))
			assert.equals(4, Wheel.Pick(-101, 100, 4, 5))
			assert.equals(1, Wheel.Pick(99, 100, 4, 5))
			assert.equals(2, Wheel.Pick(101, 100, 4, 5))
		end)

		it("selects the only slot in every direction", function()
			assert.equals(1, Wheel.Pick(0, -100, 1, 5))
		end)
	end)

	describe("slice edges", function()
		it("puts the divider halfway between two slots", function()
			assert.near(math.pi / 4, Wheel.DividerAngle(1, 4), 1e-9)
		end)

		it("spans one interval around the slot center", function()
			local low, high = Wheel.SliceRange(1, 4)
			assert.near(math.pi / 4, low, 1e-9)
			assert.near(3 * math.pi / 4, high, 1e-9)
		end)
	end)

	describe("Chord", function()
		it("is nil for one slot", function()
			assert.is_nil(Wheel.Chord(1, 100))
		end)

		it("is the side of the square for four slots", function()
			assert.near(100 * math.sqrt(2), Wheel.Chord(4, 100), 1e-9)
		end)
	end)

	describe("Ease", function()
		it("starts at 0, ends at 1, and is 0.5 halfway", function()
			assert.equals(0, Wheel.Ease(0))
			assert.equals(1, Wheel.Ease(1))
			assert.equals(0.5, Wheel.Ease(0.5))
		end)
	end)
end)
