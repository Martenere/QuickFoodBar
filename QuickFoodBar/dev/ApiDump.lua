-- The client's API by name, for development: "/qfb api" saves every C_ namespace's functions, the
-- global functions and the Enum tables, then asks for the reload that writes them to disk.
-- scripts/api.sh searches the result. Names only: what a function takes and returns is not known.
--
-- QuickFoodBarSelfTest.api = {
--   client = "1.60.1 build 71619", at = time(),
--   namespaces = { C_Item = { "GetItemSpell", ... } }, globals = { "GetItemInfo", ... },
--   enums = { ItemClass = { Consumable = 0, ... } },
-- }
local _, ns = ...

local ApiDump = {}
ns.ApiDump = ApiDump

-- The keys of `source` that `keep(key, value)` takes, sorted. A table the client does not let
-- addons read gives what was read before the error.
local function Names(source, keep)
	local out = {}
	pcall(function()
		for key, value in pairs(source) do
			if type(key) == "string" and keep(key, value) then out[#out + 1] = key end
		end
	end)
	table.sort(out)
	return out
end

local function IsFunction(_, value)
	return type(value) == "function"
end

-- "/qfb api".
function ApiDump.Start()
	local version, build = GetBuildInfo()
	local api = { client = tostring(version) .. " build " .. tostring(build), at = time(), namespaces = {}, enums = {} }
	local spaces, functions = 0, 0
	for _, name in ipairs(Names(_G, function(key, value) return key:sub(1, 2) == "C_" and type(value) == "table" end)) do
		api.namespaces[name] = Names(_G[name], IsFunction)
		spaces, functions = spaces + 1, functions + #api.namespaces[name]
	end
	api.globals = Names(_G, IsFunction)
	for _, name in ipairs(Names(Enum or {}, function(_, value) return type(value) == "table" end)) do
		local values = {}
		pcall(function()
			for key, value in pairs(Enum[name]) do
				if type(key) == "string" and type(value) == "number" then values[key] = value end
			end
		end)
		api.enums[name] = values
	end
	ns.Diagnostics.Saved().api = api
	ns.Diagnostics.AskReload(ns.TITLE .. " api: " .. spaces .. " namespaces with " .. functions .. " functions, "
		.. #api.globals .. " global functions.")
end
