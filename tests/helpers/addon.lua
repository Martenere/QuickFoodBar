-- Load addon files the way WoW does: each file gets (addonName, ns).
local Addon = {}

Addon.NAME = "ConsumableWheel"
Addon.ROOT = "ConsumableWheel/"

function Addon.Load(files)
	local ns = {}
	for _, file in ipairs(files) do
		local chunk = assert(loadfile(Addon.ROOT .. file))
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
	local xml = io.open(Addon.ROOT .. "Load.xml"):read("*a")
	for file in xml:gmatch('<Script file="([^"]+)"') do
		files[#files + 1] = (file:gsub("\\", "/"))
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
