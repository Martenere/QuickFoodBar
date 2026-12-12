local Addon = require("tests.helpers.addon")

describe("Guard.Wrap", function()
	local Guard = Addon.Load({ "core/Guard.lua" }).Guard

	it("passes arguments through", function()
		local got
		Guard.Wrap(function(a, b) got = a + b end, error)(2, 3)
		assert.equals(5, got)
	end)

	it("reports an error instead of raising it", function()
		local reported = {}
		local wrapped = Guard.Wrap(function() error("boom", 0) end, function(m) table.insert(reported, m) end)
		wrapped()
		assert.same({ "boom" }, reported)
	end)

	it("reports the same error only once", function()
		local count = 0
		local wrapped = Guard.Wrap(function() error("boom", 0) end, function() count = count + 1 end)
		wrapped()
		wrapped()
		assert.equals(1, count)
	end)
end)
