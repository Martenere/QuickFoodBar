-- User options with defaults. Pure Lua: the saved table is passed in.
local _, ns = ...

local Options = {}
ns.Options = Options

Options.DEFAULTS = {
	style = "neutral", -- list look: "blizzlike", "neutral" or "hypermodern" (see ui/Theme.lua)
	fullEffectText = false, -- false: short summary under the item name; true: the whole effect text
	dimWhenFull = true, -- grey the name and icon of wasted items: health/mana-only food at full, buff items whose effect is active
	keyMode = "hold", -- "hold": the list shows while the key is held; "press": a press opens or closes it
	openAt = "mouse", -- "mouse": first row under the cursor; "fixed": first row at openX, openY
	buttonByBar = false, -- true: the action bar button always opens the list by the bar, whatever openAt says
	instant = false, -- true: the list shows and hides at once, with no fade, fold or slide
	afterUse = "close", -- after an item is used: "close" the list, stay open for "buffs" items only, or stay "open"
	openX = 0, openY = 0, -- fixed position: offset of the first row's middle from the screen centre (UI units)
	selectMode = "free", -- "free": the lit row is the row under the mouse; "slide": see ListView
	slideStep = 32, -- slide mode: mouse travel (UI units) to move the lit row by one
	accentColor = "cyan", -- Hypermodern accent: a name in Options.ACCENTS, or "custom" (accentCustom)
	accentCustom = "4DCCFF", -- custom accent as a colour code (RRGGBB)
	blizzlikeVariant = "current", -- Blizzlike look: "current", "dialog", "tooltip" or "actionbar"
	welcomeDismissed = false, -- true: never show the first-use window, even with no way to open the list
	buffItems = true, -- false: food and drink only; no Buffs pill (elixirs, scrolls, weapon and camp items)
	buffElixir = true, buffScroll = true, buffWeapon = true, buffCamp = true, -- false: that kind of buff item is left out (see Categories `option`)
	debugEffectTexts = false, -- true: the list shows EffectSamples instead of the bags (checks the parser)
}

-- Allowed values of the choice options.
Options.CHOICES = {
	style = { blizzlike = true, neutral = true, hypermodern = true },
	keyMode = { hold = true, press = true },
	openAt = { mouse = true, fixed = true },
	afterUse = { close = true, buffs = true, open = true },
	selectMode = { free = true, slide = true },
	accentColor = { cyan = true, gold = true, purple = true, custom = true },
	blizzlikeVariant = { current = true, dialog = true, tooltip = true, actionbar = true },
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

-- Back to a fresh install: every saved value goes, then the defaults are filled in. Changes `db` in
-- place, so whoever holds it (the Settings page) sees the change.
function Options.Reset(db)
	for key in pairs(db) do db[key] = nil end
	return Options.Init(db)
end

-- Hypermodern accent presets ({ r, g, b }, 0..1).
Options.ACCENTS = {
	cyan = { 0.3, 0.8, 1 },
	gold = { 1, 0.82, 0 },
	purple = { 0.7, 0.45, 1 },
}

-- A colour code ("#4DCCFF" or "4dccff", spaces around allowed) as { r, g, b }, or nil.
function Options.ParseHex(text)
	local hex = type(text) == "string" and text:match("^%s*#?(%x%x%x%x%x%x)%s*$")
	if not hex then return nil end
	return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
end

-- { r, g, b } as a colour code "RRGGBB".
function Options.Hex(color)
	local function Byte(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) end
	return string.format("%02X%02X%02X", Byte(color[1]), Byte(color[2]), Byte(color[3]))
end

-- The Hypermodern accent colour now. A custom code that does not parse gives the default preset.
function Options.Accent()
	local name = Options.Get("accentColor")
	if name == "custom" then
		return Options.ParseHex(Options.Get("accentCustom")) or Options.ACCENTS[Options.DEFAULTS.accentColor]
	end
	return Options.ACCENTS[name] or Options.ACCENTS[Options.DEFAULTS.accentColor]
end

function Options.Get(key)
	local db = Options.db
	if db and db[key] ~= nil then return db[key] end
	return Options.DEFAULTS[key]
end
