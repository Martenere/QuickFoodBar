local Addon = require("tests.helpers.addon")

describe("ListLayout", function()
	local ListLayout = Addon.Load({ "core/ListLayout.lua" }).ListLayout

	describe("Stack", function()
		it("returns no rows and no height for an empty list", function()
			local tops, height = ListLayout.Stack({}, 2)
			assert.same({}, tops)
			assert.equals(0, height)
		end)

		it("stacks rows with a gap between them", function()
			local tops, height = ListLayout.Stack({ 44, 60, 44 }, 2)
			assert.same({ 0, 46, 108 }, tops)
			assert.equals(152, height)
		end)
	end)

	describe("Place", function()
		it("puts the middle of the first row under the cursor", function()
			local left, top = ListLayout.Place(500, 600, 300, 200, 44, 50, 1920, 1080)
			assert.equals(450, left)
			assert.equals(622, top)
		end)

		it("moves up when the list would go below the screen", function()
			local _, top = ListLayout.Place(500, 100, 300, 400, 44, 50, 1920, 1080)
			assert.equals(400, top)
		end)

		it("stays inside the left and right screen edges", function()
			assert.equals(0, (ListLayout.Place(10, 600, 300, 200, 44, 50, 1920, 1080)))
			assert.equals(1620, (ListLayout.Place(1900, 600, 300, 200, 44, 50, 1920, 1080)))
		end)

		it("stays below the top screen edge", function()
			local _, top = ListLayout.Place(500, 1075, 300, 200, 44, 50, 1920, 1080)
			assert.equals(1080, top)
		end)
	end)

	describe("Beside", function()
		local bar = { centerX = 960, top = 100, bottom = 40 }

		it("opens centred on the button, just above its bar", function()
			local left, top = ListLayout.Beside(bar, 300, 200, 6, 1920, 1080)
			assert.equals(810, left)
			assert.equals(306, top) -- bottom edge at 106: 6 above the bar
		end)

		it("opens below the bar when there is no room above", function()
			local high = { centerX = 960, top = 1060, bottom = 1000 }
			local _, top = ListLayout.Beside(high, 300, 200, 6, 1920, 1080)
			assert.equals(994, top)
		end)

		it("stays on the screen at the edges", function()
			local left = ListLayout.Beside({ centerX = 20, top = 100, bottom = 40 }, 300, 200, 6, 1920, 1080)
			assert.equals(0, left)
			left = ListLayout.Beside({ centerX = 1910, top = 100, bottom = 40 }, 300, 200, 6, 1920, 1080)
			assert.equals(1620, left)
		end)
	end)
end)
