-- Load addon files the way WoW does: each file gets (addonName, ns).
local Addon = {}

Addon.NAME = "QuickFoodBar"
Addon.ROOT = "QuickFoodBar/"

-- Path of a module: its file name without ".lua" ("EffectParser", "enUS"), found in Load.xml, so a
-- file can move to another folder without any test changing. A path ("core/Options.lua") is kept.
function Addon.Path(module)
	if module:find("/", 1, true) or module:match("%.lua$") then return module end
	local found
	for _, file in ipairs(Addon.LoadFiles()) do
		if file:match("([^/]+)%.lua$") == module then
			assert(not found, "two files named " .. module .. ".lua in Load.xml")
			found = file
		end
	end
	return assert(found, "no file " .. module .. ".lua in Load.xml")
end

-- Load modules (or paths) in the given order.
function Addon.Load(modules)
	local ns = {}
	for _, module in ipairs(modules) do
		local chunk = assert(loadfile(Addon.ROOT .. Addon.Path(module)))
		chunk(Addon.NAME, ns)
	end
	return ns
end

-- File paths listed in the TOC, with "/" separators.
function Addon.TocFiles()
	local files = {}
	for line in io.lines(Addon.ROOT .. Addon.NAME .. ".toc") do
		line = line:gsub("%s+$", "")
		if line ~= "" and not line:match("^#") then
			files[#files + 1] = (line:gsub("\\", "/"))
		end
	end
	return files
end

-- Script files included by Load.xml, in load order, with "/" separators.
function Addon.LoadFiles()
	local files = {}
	local f = assert(io.open(Addon.ROOT .. "Load.xml"))
	local xml = f:read("*a")
	f:close()
	for file in xml:gmatch('<Script file="([^"]+)"') do
		files[#files + 1] = (file:gsub("\\", "/"))
	end
	return files
end

-- What turns a food spell into what the list shows, then `modules`.
function Addon.WithEffects(modules)
	local files = { "Groups" }
	for _, file in ipairs(Addon.LoadFiles()) do
		if file:match("^core/effect/") then files[#files + 1] = file end
	end
	for _, module in ipairs(modules) do
		if module ~= "Groups" then files[#files + 1] = module end
	end
	return files
end

-- Load.xml files that run without a game client: everything but ui/ and Main.lua.
function Addon.LogicFiles()
	local files = {}
	for _, file in ipairs(Addon.LoadFiles()) do
		if not file:match("^ui/") and file ~= "Main.lua" then files[#files + 1] = file end
	end
	return files
end

return Addon
