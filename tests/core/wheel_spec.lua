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
