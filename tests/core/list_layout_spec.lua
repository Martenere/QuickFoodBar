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

	describe("Pick", function()
		local tops, heights = { 0, 46, 108 }, { 44, 60, 44 }

		it("picks the row under the cursor", function()
			assert.equals(1, ListLayout.Pick(10, 0, 300, tops, heights))
			assert.equals(2, ListLayout.Pick(10, 50, 300, tops, heights))
			assert.equals(3, ListLayout.Pick(10, 152, 300, tops, heights))
		end)

		it("gives a gap to the row above it", function()
			assert.equals(1, ListLayout.Pick(10, 45, 300, tops, heights))
		end)

		it("picks nothing outside the list", function()
			assert.is_nil(ListLayout.Pick(10, -1, 300, tops, heights))
			assert.is_nil(ListLayout.Pick(10, 153, 300, tops, heights))
			assert.is_nil(ListLayout.Pick(-1, 10, 300, tops, heights))
			assert.is_nil(ListLayout.Pick(301, 10, 300, tops, heights))
		end)

		it("picks nothing in an empty list", function()
			assert.is_nil(ListLayout.Pick(0, 0, 300, {}, {}))
		end)
	end)

	describe("ColumnWidth", function()
		it("fits the widest text", function()
			assert.equals(180, ListLayout.ColumnWidth({ 120, 180, 90 }, 80, 260))
		end)

		it("is not less than the minimum", function()
			assert.equals(80, ListLayout.ColumnWidth({ 30 }, 80, 260))
			assert.equals(80, ListLayout.ColumnWidth({}, 80, 260))
		end)

		it("is not more than the maximum", function()
			assert.equals(260, ListLayout.ColumnWidth({ 900 }, 80, 260))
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
end)
