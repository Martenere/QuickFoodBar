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

	describe("after_each", function()
		local log = {}
		after_each(function() table.insert(log, "after") end)

		it("runs after a test", function() table.insert(log, "test") end)

		it("ran after the previous test", function()
			assert.same({ "test", "after" }, log)
		end)
	end)
end)
