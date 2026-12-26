-- Search the client's API names saved by "/qfb api" (QuickFoodBar/dev/ApiDump.lua).
-- lua api.lua SAVED_FILE [WORD ...]: the names that hold every word, whatever the case.
local env = {}
local chunk = assert(loadfile(arg[1]))
setfenv(chunk, env)
chunk()
local api = env.QuickFoodBarSelfTest and env.QuickFoodBarSelfTest.api
if not api then
	io.stderr:write("No API names saved. In game, type: /qfb api\n")
	os.exit(2)
end

local words = {}
for i = 2, #arg do words[#words + 1] = arg[i]:lower() end

local function Fits(name)
	name = name:lower()
	for _, word in ipairs(words) do
		if not name:find(word, 1, true) then return false end
	end
	return true
end

local out = {}
for space, names in pairs(api.namespaces) do
	for _, name in ipairs(names) do
		local full = space .. "." .. name
		if Fits(full) then out[#out + 1] = full end
	end
end
for _, name in ipairs(api.globals) do
	if Fits(name) then out[#out + 1] = name end
end
for enum, values in pairs(api.enums) do
	for key, value in pairs(values) do
		local full = "Enum." .. enum .. "." .. key
		if Fits(full) then out[#out + 1] = full .. " = " .. value end
	end
end
table.sort(out)
print("Client " .. api.client .. ", saved " .. os.date("%Y-%m-%d %H:%M:%S", api.at) .. ": " .. #out .. " names.")
for _, line in ipairs(out) do print(line) end
