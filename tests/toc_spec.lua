local Addon = require("tests.helpers.addon")

describe("TOC", function()
	local listed = {}
	for _, file in ipairs(Addon.TocFiles()) do listed[file] = true end

	it("lists only files that exist", function()
		for file in pairs(listed) do
			assert.truthy(io.open(Addon.ROOT .. file), "missing file: " .. file)
		end
	end)

	it("lists every Lua file in the addon", function()
		local find = io.popen("cd " .. Addon.ROOT .. " && find . -name '*.lua'")
		for path in find:lines() do
			local file = path:gsub("^%./", "")
			assert.truthy(listed[file], "not in TOC: " .. file)
		end
		find:close()
	end)
end)
