-- Self-test in each UI suite, for development: "/qfb selftest suites" runs the self-test once with
-- Blizzard's own UI and once per installed suite in Suites.LIST, each alone. Each step turns the
-- suites on or off for this character and needs one reload, which the client allows only from a click
-- or key (the self-test's popup), so the player clicks Reload once per step. The last step puts the
-- player's addons back as they were; "/qfb selftest suites restore" does that at any time.
--
-- QuickFoodBarSelfTest.suites = { steps, at, before = { [suite] = enabled }, who, reports }
-- while a run goes on; .suitesRun counts finished runs, .suitesLast = the last run's reports.
local _, ns = ...

local Suites = {}
ns.Suites = Suites

-- Each suite by its main addon: its modules need it, so they do not load without it.
Suites.LIST = { "FlareUI", "EllesmereUI", "DaylightUI" }
Suites.NONE = "Blizzard UI"

local function Say(text)
	print(ns.TITLE .. " suites: " .. text)
end

local function Exists(name)
	local ok, found, _, _, _, reason = pcall(C_AddOns.GetAddOnInfo, name)
	return ok and found ~= nil and reason ~= "MISSING"
end

function Suites.Installed()
	local installed = {}
	for _, name in ipairs(Suites.LIST) do
		if Exists(name) then installed[#installed + 1] = name end
	end
	return installed
end

-- The client's addon calls for the character in `who` ({ character, swapped }): which name it takes
-- and in which order differs between clients (Suites.Who finds out).
local function Call(fn, name, who)
	if who.swapped then return fn(who.character, name) end
	return fn(name, who.character)
end

local function State(name, who)
	local ok, state = pcall(Call, C_AddOns.GetAddOnEnableState, name, who)
	return ok and type(state) == "number" and state or nil
end

-- wanted(name) -> true to turn that suite on. The client keeps the change only once saved
-- (Blizzard's addon list saves before its reload too).
local function Set(plan, wanted)
	for name in pairs(plan.before) do
		Call(wanted(name) and C_AddOns.EnableAddOn or C_AddOns.DisableAddOn, name, plan.who)
	end
	if C_AddOns.SaveAddOns then C_AddOns.SaveAddOns() end
end

local function Apply(plan, step)
	Set(plan, function(name) return name == step end)
end

local function Loaded()
	local loaded = {}
	for _, name in ipairs(Suites.LIST) do
		if C_AddOns.IsAddOnLoaded(name) then loaded[#loaded + 1] = name end
	end
	return loaded
end

-- How to name this character to the addon API: the way whose enable states match what loaded at
-- login. A name the client does not know reads wrong states and changes nothing.
-- Returns it, or nil and what each way gave (saved for scripts/selftest.sh --suites).
function Suites.Who()
	local name, realm = UnitFullName and UnitFullName("player")
	local characters = { UnitGUID and UnitGUID("player"), UnitName("player"), name and realm and name .. "-" .. realm }
	local probe = { loaded = Loaded(), tried = {} }
	for _, swapped in ipairs({ false, true }) do
		for _, character in ipairs(characters) do
			local who, states, matches = { character = character, swapped = swapped }, {}, true
			for _, suite in ipairs(Suites.Installed()) do
				local state = State(suite, who)
				states[suite] = state or "error"
				matches = matches and state ~= nil and (state > 0) == (C_AddOns.IsAddOnLoaded(suite) and true or false)
			end
			if matches then return who end
			probe.tried[#probe.tried + 1] = { character = character, swapped = swapped, states = states }
		end
	end
	return nil, probe
end

function Suites.Start()
	if not (C_AddOns and C_AddOns.EnableAddOn) then return Say("this client cannot turn addons on or off.") end
	local saved = ns.Diagnostics.Saved()
	if saved.suites then
		Say("going on with " .. saved.suites.steps[saved.suites.at] .. ".")
		Apply(saved.suites, saved.suites.steps[saved.suites.at])
		return ns.Diagnostics.Request(false)
	end
	if #Suites.Installed() == 0 then return Say("none of " .. table.concat(Suites.LIST, ", ") .. " is installed.") end
	local who, probe = Suites.Who()
	saved.suitesProbe = probe
	if not who then
		return Say("cannot tell how this client names your character, so nothing was switched. Details: scripts/selftest.sh --suites after a /reload.")
	end
	local plan = { steps = { Suites.NONE }, at = 1, before = {}, who = who, reports = {} }
	for _, name in ipairs(Suites.Installed()) do
		plan.steps[#plan.steps + 1] = name
		plan.before[name] = State(name, who) > 0
	end
	saved.suites = plan
	Apply(plan, plan.steps[1])
	Say("testing " .. table.concat(plan.steps, ", ") .. ". Click Reload at each popup.")
	ns.Diagnostics.Request(false)
end

-- Turn every suite back on or off as before the run. Returns false when no run goes on.
function Suites.Restore()
	local saved = ns.Diagnostics.Saved()
	local plan = saved.suites
	if not plan then return false end
	Set(plan, function(name) return plan.before[name] end)
	saved.suites = nil
	return true
end

-- "/qfb selftest suites restore": stop a run and ask for the reload that loads the addons as before.
function Suites.Stop()
	if not Suites.Restore() then return Say("no run is going on.") end
	ns.Diagnostics.Saved().pending = nil
	ns.Diagnostics.AskReload(ns.TITLE .. " suites: your addons are back as they were.")
end

-- After a self-test run: keep the report for the step under test and turn on the
-- next step's suite. Returns what to add to the popup text; nil when no suite run goes on.
function Suites.Next(report)
	local saved = ns.Diagnostics.Saved()
	local plan = saved.suites
	if not plan then return nil end
	report.suite, report.loaded = plan.steps[plan.at], Loaded()
	local problems, failed = {}, report.failed
	for _, result in ipairs(report.results or {}) do
		if not result.ok then problems[result.name] = result.problems end
	end
	local want = report.suite == Suites.NONE and "" or report.suite
	if table.concat(report.loaded, ", ") ~= want then
		local states = {}
		for name in pairs(plan.before) do states[#states + 1] = name .. "=" .. tostring(State(name, plan.who)) end
		table.sort(states)
		problems.switch = { "loaded " .. (want == "" and "no suite" or want) .. " expected, got "
			.. (#report.loaded > 0 and table.concat(report.loaded, ", ") or "none")
			.. " (enable states: " .. table.concat(states, " ") .. ")" }
		failed = failed + 1
	end
	local anchor
	for _, result in ipairs(report.results or {}) do
		if result.name == "anchor" then anchor = result.data end
	end
	plan.reports[#plan.reports + 1] = { suite = report.suite, loaded = report.loaded, run = report.run,
		summary = report.summary, failed = failed, problems = problems, anchor = anchor }
	plan.at = plan.at + 1
	local step = plan.steps[plan.at]
	if step then
		Apply(plan, step)
		saved.pending = { shots = false }
		return " Next: " .. step .. "."
	end
	saved.suitesRun, saved.suitesLast = (saved.suitesRun or 0) + 1, plan.reports
	Suites.Restore()
	return " Every suite is done; your addons are back as they were."
end

-- After a login with no self-test waiting: a run that stopped halfway leaves the suites switched.
function Suites.Remind()
	if ns.Diagnostics.Saved().suites then
		Say("a run stopped halfway, so your suites are still switched. /qfb selftest suites goes on, /qfb selftest suites restore puts them back.")
	end
end
