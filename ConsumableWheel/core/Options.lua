-- User options with defaults. Pure Lua: the saved table is passed in.
local _, ns = ...

local Options = {}
ns.Options = Options

Options.DEFAULTS = {
	fullEffectText = false, -- false: short summary under the item name; true: the whole effect text
	keyMode = "hold", -- "hold": the list shows while the key is held; "press": a press opens or closes it
	openAt = "mouse", -- "mouse": first row under the cursor; "center": first row in the middle of the screen
	selectMode = "free", -- "free": the lit row is the row under the mouse; "slide": see ListView
	slideStep = 32, -- slide mode: mouse travel (UI units) to move the lit row by one
}

-- db: the saved table (nil on first run). Returns it with defaults filled in.
function Options.Init(db)
	db = db or {}
	for key, value in pairs(Options.DEFAULTS) do
		if db[key] == nil then db[key] = value end
	end
	Options.db = db
	return db
end

function Options.Get(key)
	local db = Options.db
	if db and db[key] ~= nil then return db[key] end
	return Options.DEFAULTS[key]
end
