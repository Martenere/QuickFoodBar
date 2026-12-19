-- Self-test runner: runs named checks and returns plain results that can be saved. Pure Lua: the
-- checks that call the WoW API are registered by dev/Diagnostics.lua.
--
-- A check is run(t). It fills t.data (saved with the result) and calls t:Fail(message) or
-- t:Expect(ok, message) for each problem. A check fails when it reports a problem or raises an error.
local _, ns = ...

local SelfTest = {}
ns.SelfTest = SelfTest

SelfTest.list = {} -- { name, run }, in run order
SelfTest.MAX_DEPTH = 8 -- deeper tables are saved as "<deep>"

-- Register a check. A check with the same name replaces the old one, so a file can be reloaded.
function SelfTest.Add(name, run)
	for _, check in ipairs(SelfTest.list) do
		if check.name == name then
			check.run = run
			return
		end
	end
	SelfTest.list[#SelfTest.list + 1] = { name = name, run = run }
end

local function Traceback(err)
	if debug and debug.traceback then return debug.traceback(tostring(err), 2) end
	return tostring(err)
end

-- A copy of `value` that holds only strings, numbers, booleans and tables of them, so the client
-- can save it. Functions and other objects become "<type>", frames "<frame Name>", secret values
-- "<secret>", loops "<loop>". isSecret(v) (optional) tells the client's secret values.
function SelfTest.Plain(value, isSecret, depth, seen)
	if isSecret and isSecret(value) then return "<secret>" end
	local kind = type(value)
	if kind == "string" or kind == "boolean" or kind == "nil" then return value end
	if kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then return tostring(value) end
		return value
	end
	if kind ~= "table" then return "<" .. kind .. ">" end
	if type(rawget(value, 0)) == "userdata" then
		local ok, name = pcall(function() return value:GetName() end)
		return "<frame " .. tostring(ok and name or "?") .. ">"
	end
	seen, depth = seen or {}, depth or 1
	if seen[value] then return "<loop>" end
	if depth > SelfTest.MAX_DEPTH then return "<deep>" end
	seen[value] = true
	local copy = {}
	for k, v in pairs(value) do
		if type(k) == "string" or type(k) == "number" then copy[k] = SelfTest.Plain(v, isSecret, depth + 1, seen) end
	end
	seen[value] = nil
	return copy
end

-- Run `checks` (default: SelfTest.list) in order. Returns
-- { passed, failed, results = { { name, ok, problems = { message... }, data } } }.
function SelfTest.Run(checks, isSecret)
	local results, failed = {}, 0
	for _, check in ipairs(checks or SelfTest.list) do
		local t = { data = {}, problems = {} }
		function t:Fail(message) self.problems[#self.problems + 1] = tostring(message) end
		function t:Expect(ok, message)
			if not ok then self:Fail(message) end
			return ok
		end
		local ok, err = xpcall(function() check.run(t) end, Traceback)
		if not ok then t:Fail("error: " .. tostring(err)) end
		local passed = #t.problems == 0
		if not passed then failed = failed + 1 end
		results[#results + 1] = { name = check.name, ok = passed, problems = t.problems, data = SelfTest.Plain(t.data, isSecret) }
	end
	return { passed = #results - failed, failed = failed, results = results }
end

-- "6 passed, 1 failed: api" for a report from Run.
function SelfTest.Summary(report)
	local text = report.passed .. " passed, " .. report.failed .. " failed"
	local names = {}
	for _, result in ipairs(report.results) do
		if not result.ok then names[#names + 1] = result.name end
	end
	if #names > 0 then text = text .. ": " .. table.concat(names, ", ") end
	return text
end
