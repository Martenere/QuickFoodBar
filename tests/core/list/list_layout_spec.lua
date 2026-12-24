local Addon = require("tests.helpers.addon")

describe("ListLayout", function()
	local ListLayout = Addon.Load({ "ListLayout" }).ListLayout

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

		describe("beside a tall bar", function()
			local W, H, GAP = 300, 200, 6
			local function Bar(left, centerY)
				return { left = left, right = left + 40, top = 800, bottom = 300, centerX = left + 20, centerY = centerY or 500 }
			end

			it("opens beside the bar from its top button too", function()
				local b = Bar(600, 780)
				local left = ListLayout.Beside(b, W, H, GAP, 1920, 1080)
				assert.is_true(left + W <= b.left - GAP or left >= b.right + GAP)
			end)

			it("opens on the side with room, clear of the bar, level with the button", function()
				for _, b in ipairs({ Bar(1880), Bar(0), Bar(600) }) do
					local left, top = ListLayout.Beside(b, W, H, GAP, 1920, 1080)
					local clear = left + W <= b.left - GAP or left >= b.right + GAP
					assert.is_true(clear, "covers the bar at " .. b.left)
					assert.is_true(top >= b.centerY and top - H <= b.centerY, "not level with the button")
				end
			end)

			it("opens towards the middle of the screen", function()
				local left = ListLayout.Beside(Bar(1880), W, H, GAP, 1920, 1080)
				assert.is_true(left < 1880)
				left = ListLayout.Beside(Bar(0), W, H, GAP, 1920, 1080)
				assert.is_true(left > 0)
			end)

			it("stays on the screen next to a button at the top or bottom", function()
				for _, y in ipairs({ 1075, 5 }) do
					local _, top = ListLayout.Beside(Bar(1880, y), W, H, GAP, 1920, 1080)
					assert.is_true(top <= 1080 and top - H >= 0)
				end
			end)
		end)

		describe("next to a wide bar", function()
			local W, H, GAP = 300, 200, 6
			-- 12 x `rows` buttons of 40 from x 600, the button in the last column of the bottom row.
			local function Bar(bottom, rows)
				return { left = 600, right = 1080, top = bottom + rows * 40, bottom = bottom, centerX = 1060, centerY = bottom + 20 }
			end

			it("opens above or below the bar, not beside it, from its end button", function()
				for _, b in ipairs({ Bar(40, 1), Bar(900, 1) }) do
					local left, top = ListLayout.Beside(b, W, H, GAP, 1920, 1080)
					assert.is_true(top - H >= b.top + GAP or top <= b.bottom - GAP, "beside the bar at " .. b.bottom)
					assert.is_true(left <= b.centerX and left + W >= b.centerX, "not over the button")
				end
			end)

			it("never covers the bar while the list fits somewhere", function()
				for _, b in ipairs({ Bar(40, 1), Bar(40, 2), Bar(500, 3), Bar(1000, 2) }) do
					local left, top = ListLayout.Beside(b, W, H, GAP, 1920, 1080)
					local apart = left + W <= b.left or left >= b.right or top - H >= b.top or top <= b.bottom
					assert.is_true(apart, "covers the bar at " .. b.bottom)
				end
			end)

			it("stays on the screen when the list fits nowhere", function()
				local left, top = ListLayout.Beside(Bar(500, 1), 1900, 1000, GAP, 1920, 1080)
				assert.is_true(left >= 0 and left + 1900 <= 1920 and top <= 1080 and top - 1000 >= 0)
			end)
		end)
	end)
end)
