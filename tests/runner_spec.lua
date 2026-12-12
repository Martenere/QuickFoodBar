describe("runner", function()
	local calls = 0
	before_each(function() calls = calls + 1 end)

	it("runs before_each before each test", function()
		assert.equals(1, calls)
	end)

	it("compares tables deeply", function()
		assert.same({ a = { 1, 2 } }, { a = { 1, 2 } })
	end)

	it("detects a failed assertion", function()
		assert.is_false(pcall(assert.equals, 1, 2))
	end)
end)
