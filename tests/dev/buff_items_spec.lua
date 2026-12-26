-- scripts/buff_items.lua: the generated camp and weapon IDs from a saved English harvest.
describe("the export of the camp and weapon IDs", function()
	local Buff, harvest
	local STONE, KIT = "Increase sharp weapon damage by 2 for 30 minutes.", "Builds a basic campfire."

	before_each(function()
		Buff = dofile("scripts/buff_items.lua")
		harvest = {
			client = "1.60.1 build 1", done = true, items = {}, missing = {},
			other = {
				items = {
					[10] = { name = "Stone", use = STONE, spellID = 1 },
					[11] = { name = "Oil", spell = STONE, spellID = 2 }, -- no Use line: judged by its spell text
					[20] = { name = "Kit", use = KIT, spellID = 3 },
					[30] = { name = "Trail mix", use = "Eat a handful.", spellID = 4 },
					[40] = { name = "Torch", spellID = 5 },
					[50] = {},
				},
				missing = { [11] = true, [40] = true, [50] = true },
			},
		}
	end)

	-- The table the generated file gives the addon.
	local function Load(content)
		local ns = {}
		assert(loadstring(content))("QuickFoodBar", ns)
		return ns.BuffItems
	end

	it("writes the items the rule picks, each in its list, and the harvest's client", function()
		local items = Load(Buff.Generate(harvest))
		assert.same({ [10] = true, [11] = true }, items.weapon)
		assert.same({ [20] = true }, items.camp)
		assert.equals(harvest.client, items.client)
	end)

	it("names each item beside its ID", function()
		assert.truthy(Buff.Generate(harvest):find("[20] = true, -- Kit", 1, true))
	end)

	it("reports how many it read and picked, and the items whose text never loaded", function()
		local _, report = Buff.Generate(harvest)
		assert.equals(6, report.read)
		assert.equals(2, report.weapon)
		assert.equals(1, report.camp)
		assert.same({ { id = 40, name = "Torch" } }, report.unloaded)
		assert.same({ 50 }, report.unknown)
	end)

	it("gives no list from a harvest that is not finished, has no other consumables, or is missing", function()
		harvest.done = nil
		assert.is_nil((Buff.Generate(harvest)))
		harvest.done, harvest.other = true, nil
		assert.is_nil((Buff.Generate(harvest)))
		assert.is_nil((Buff.Generate(nil)))
	end)

	describe("to a file", function()
		local out = (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp") .. "/quickfoodbar_buff_items_spec.lua"
		local realPrint, printed, realStderr = print, nil, io.stderr

		local function Content()
			local f = assert(io.open(out, "rb"))
			local content = f:read("*a")
			f:close()
			return content
		end

		before_each(function()
			local f = assert(io.open(out, "wb"))
			f:write("the list before")
			f:close()
			printed = {}
			print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
			io.stderr = { write = function(_, text) printed[#printed + 1] = text end }
			Buff.Read = function() return harvest end
		end)

		after_each(function()
			print, io.stderr = realPrint, realStderr
			os.remove(out)
		end)

		it("writes the list and names the items whose text never loaded", function()
			assert.is_true(Buff.Write("saved.lua", out))
			assert.same({ [20] = true }, Load(Content()).camp)
			assert.truthy(table.concat(printed, "\n"):find("40 Torch", 1, true))
		end)

		it("leaves the file as it is and fails for a harvest that is not finished or has no other consumables", function()
			harvest.done = nil
			assert.is_false(Buff.Write("saved.lua", out))
			assert.equals("the list before", Content())
			harvest.done, harvest.other = true, nil
			assert.is_false(Buff.Write("saved.lua", out))
			assert.equals("the list before", Content())
			assert.truthy(#printed > 0)
		end)
	end)
end)
