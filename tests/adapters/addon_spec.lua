local Addon = require("tests.helpers.addon")

describe("AddOn", function()
	after_each(function() C_AddOns = nil end)

	it("shows the TOC title as the addon name", function()
		C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Title" and "QuickFoodBar" or nil end }
		assert.equals("QuickFoodBar", Addon.Load({ "adapters/AddOn.lua" }).TITLE)
	end)

	it("falls back to the folder name", function()
		assert.equals("ConsumableWheel", Addon.Load({ "adapters/AddOn.lua" }).TITLE)
	end)

	it("is titled QuickFoodBar in the TOC", function()
		local toc = io.open("ConsumableWheel/ConsumableWheel.toc"):read("*a")
		assert.truthy(toc:find("## Title: QuickFoodBar\n", 1, true))
	end)
end)
