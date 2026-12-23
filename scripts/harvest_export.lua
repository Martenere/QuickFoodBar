-- Write the harvested Use texts (see QuickFoodBar/dev/Harvest.lua) as a test fixture.
-- Usage: lua5.1 scripts/harvest_export.lua <SavedVariables/QuickFoodBar.lua> list
--          prints the harvested locales: "<locale> <done 1/0> <started: time() of the last run>"
--        lua5.1 scripts/harvest_export.lua <SavedVariables/QuickFoodBar.lua> <locale> <out.lua>
--          writes tests/fixtures/effect_texts_<locale>.lua-style data and prints a summary

local file, locale, out = arg[1], arg[2], arg[3]

-- The saved variables are Lua that sets globals: run it with access to nothing else.
local env = {}
local chunk = assert(loadfile(file))
setfenv(chunk, env)
assert(pcall(chunk))
local harvests = (env.QuickFoodBarSelfTest or {}).harvest or {}

if locale == "list" then
	for name, harvest in pairs(harvests) do
		print(name .. " " .. (harvest.done and 1 or 0) .. " " .. (tonumber(harvest.started) or 0))
	end
	os.exit(0)
end

local harvest = harvests[locale]
if not harvest then
	io.stderr:write("No harvest for " .. tostring(locale) .. ". In game, with that client language: /qfb harvest\n")
	os.exit(2)
end

local ids = {}
for id in pairs(harvest.items) do ids[#ids + 1] = id end
table.sort(ids)

local lines = {
	"-- Use texts of every food and drink item in the WoW Forever client (" .. locale .. ", " .. tostring(harvest.client) .. ").",
	"-- Written by scripts/harvest.sh from /qfb harvest: do not edit by hand, harvest again.",
	"-- text: the Use text as Items.EffectText returns it; nil when the item has none.",
	"-- spell: the spell description, only where the tooltip's Use line never loaded (missing = true).",
	"-- spellID: the item's Use spell, the key of core/effect/EffectData.lua.",
	"return {",
	string.format("\tlocale = %q, client = %q, done = %s,", locale, tostring(harvest.client), tostring(harvest.done == true)),
	"\titems = {",
}
local withText, missing = 0, 0
for _, id in ipairs(ids) do
	local item = harvest.items[id]
	local fields = { "id = " .. id, string.format("name = %q", tostring(item.name)) }
	if item.use then
		withText = withText + 1
		fields[#fields + 1] = string.format("text = %q", item.use)
	end
	if harvest.missing[id] then
		missing = missing + 1
		fields[#fields + 1] = "missing = true"
		if item.spell then fields[#fields + 1] = string.format("spell = %q", item.spell) end
	end
	if item.spellID then fields[#fields + 1] = "spellID = " .. item.spellID end
	lines[#lines + 1] = "\t\t{ " .. table.concat(fields, ", ") .. " },"
end
lines[#lines + 1] = "\t},"
lines[#lines + 1] = "}"

local f = assert(io.open(out, "wb"))
f:write(table.concat(lines, "\n"), "\n")
f:close()
print(string.format("%s: %d items, %d with a Use text, %d missing%s -> %s", locale, #ids, withText, missing,
	harvest.done and "" or " (not finished: run /qfb harvest again)", out))
