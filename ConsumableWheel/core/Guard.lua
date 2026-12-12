-- Error guard for entry points. Pure Lua: the reporter is passed in.
-- WoW hides Lua errors by default, so without this a failing keybind just does nothing.
local _, ns = ...

local Guard = {}
ns.Guard = Guard

-- Wrap `fn`: an error goes to `report(message)` instead of stopping silently.
-- The same message is reported only once.
function Guard.Wrap(fn, report)
	local seen = {}
	return function(...)
		local ok, err = pcall(fn, ...)
		if not ok and not seen[err] then
			seen[err] = true
			report(err)
		end
	end
end
