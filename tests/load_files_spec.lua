local Addon = require("tests.helpers.addon")

describe("load files", function()
	it("TOC loads only Load.xml, so new files need no client restart", function()
		assert.same({ "Load.xml" }, Addon.TocFiles())
	end)

	local listed = {}
	for _, file in ipairs(Addon.LoadFiles()) do listed[file] = true end

	it("Load.xml lists only files that exist", function()
		for file in pairs(listed) do
			assert.truthy(io.open(Addon.ROOT .. file), "missing file: " .. file)
		end
	end)

	it("Load.xml lists every Lua file in the addon", function()
		local find = io.popen("cd " .. Addon.ROOT .. " && find . -name '*.lua'")
		for path in find:lines() do
			local file = path:gsub("^%./", "")
			assert.truthy(listed[file], "not in Load.xml: " .. file)
		end
		find:close()
	end)
end)
