-- User options with defaults. Pure Lua: the saved table is passed in.
local _, ns = ...

local Options = {}
ns.Options = Options

Options.DEFAULTS = {
	style = "neutral", -- list look: "blizzlike", "neutral" or "hypermodern" (see ui/Theme.lua)
	fullEffectText = false, -- false: short summary under the item name; true: the whole effect text
	dimWhenFull = true, -- grey the name and icon of health/mana-only items while that resource is full
	keyMode = "hold", -- "hold": the list shows while the key is held; "press": a press opens or closes it
	openAt = "mouse", -- "mouse": first row under the cursor; "fixed": first row at openX, openY
	openX = 0, openY = 0, -- fixed position: offset of the first row's middle from the screen centre (UI units)
	selectMode = "free", -- "free": the lit row is the row under the mouse; "slide": see ListView
	slideStep = 32, -- slide mode: mouse travel (UI units) to move the lit row by one
	welcomeDismissed = false, -- true: never show the first-use window, even with no way to open the list
	welcomeForce = false, -- debug: show the first-use window at the next login even with a key or macro
	debugEffectTexts = false, -- true: the list shows EffectSamples instead of the bags (checks the parser)
}

-- Allowed values of the choice options.
Options.CHOICES = {
	style = { blizzlike = true, neutral = true, hypermodern = true },
	keyMode = { hold = true, press = true },
	openAt = { mouse = true, fixed = true },
	selectMode = { free = true, slide = true },
}

-- db: the saved table (nil on first run). Returns it with defaults filled in; a choice option with a
-- value it no longer allows goes back to its default.
function Options.Init(db)
	db = db or {}
	for key, value in pairs(Options.DEFAULTS) do
		local choices = Options.CHOICES[key]
		if db[key] == nil or (choices and not choices[db[key]]) then db[key] = value end
	end
	Options.db = db
	return db
end

function Options.Get(key)
	local db = Options.db
	if db and db[key] ~= nil then return db[key] end
	return Options.DEFAULTS[key]
end
