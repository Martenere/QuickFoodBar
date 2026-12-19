local Addon = require("tests.helpers.addon")

describe("SelfTest", function()
	local SelfTest = Addon.Load({ "core/SelfTest.lua" }).SelfTest

	local function ResultFor(report, name)
		for _, result in ipairs(report.results) do
			if result.name == name then return result end
		end
	end

	it("passes a check that reports no problem and keeps its data", function()
		local report = SelfTest.Run({ { name = "ok", run = function(t) t.data.count = 3 end } })
		local result = ResultFor(report, "ok")
		assert.is_true(result.ok)
		assert.equals(3, result.data.count)
		assert.equals(0, report.failed)
	end)

	it("fails a check that reports a problem, and names it in the summary", function()
		local report = SelfTest.Run({
			{ name = "fine", run = function(t) t:Expect(true, "never") end },
			{ name = "broken", run = function(t) t:Expect(false, "the list is off screen") end },
		})
		local result = ResultFor(report, "broken")
		assert.is_false(result.ok)
		assert.truthy(result.problems[1]:find("off screen", 1, true))
		assert.is_true(ResultFor(report, "fine").ok)
		assert.truthy(SelfTest.Summary(report):find("broken", 1, true))
		assert.is_nil(SelfTest.Summary(report):find("fine", 1, true))
	end)

	it("fails a check that raises an error, keeps its message and runs the next check", function()
		local report = SelfTest.Run({
			{ name = "boom", run = function() error("no bags API") end },
			{ name = "after", run = function(t) t.data.ran = true end },
		})
		assert.is_false(ResultFor(report, "boom").ok)
		assert.truthy(ResultFor(report, "boom").problems[1]:find("no bags API", 1, true))
		assert.is_true(ResultFor(report, "after").data.ran)
	end)

	it("saves only plain data: no functions, frames, loops or secret values", function()
		local loop = { name = "loop" }
		loop.self = loop
		local frame = { [0] = io.stdout, GetName = function() return "QuickFoodBarList" end }
		local secret = {}
		local report = SelfTest.Run({ { name = "data", run = function(t)
			t.data = { fn = print, frame = frame, loop = loop, secret = secret, text = "Bread", n = 1, inf = math.huge }
		end } }, function(v) return v == secret end)
		local data = ResultFor(report, "data").data
		local function Plain(v)
			if type(v) == "table" then
				for k, item in pairs(v) do
					assert.truthy(type(k) == "string" or type(k) == "number")
					Plain(item)
				end
			else
				assert.truthy(type(v) == "string" or type(v) == "number" or type(v) == "boolean")
			end
		end
		Plain(data)
		assert.equals("Bread", data.text)
		assert.equals(1, data.n)
		assert.equals("loop", data.loop.name)
		assert.truthy(data.frame:find("QuickFoodBarList", 1, true))
		assert.is_false(data.secret == secret)
	end)

	it("replaces a check added again under the same name", function()
		local own = Addon.Load({ "core/SelfTest.lua" }).SelfTest
		own.Add("x", function(t) t:Fail("old") end)
		own.Add("x", function() end)
		assert.is_true(ResultFor(own.Run(), "x").ok)
	end)
end)
