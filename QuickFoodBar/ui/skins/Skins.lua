-- List skins (Options "style"). Each skin owns its whole look; the list view only uses this
-- contract, and tests/ui/skins_contract_spec.lua checks every registered skin against it, so a skin
-- keeps working when the view's behaviour changes, and the view keeps working when a skin changes.
--
-- Skin = {
--   label = "Neutral",
--   metrics = {
--     rowWidth, rowGap,        -- row width; space below each row (part of the row's click area)
--     keySpace, keyOutside,    -- room left of the rows for hotkey caps (keyOutside = true)
--     tabHeight, tabGap, tabsGap, -- tab line height; space between tabs; space below the tab line
--     inset, titleHeight,      -- panel padding; title line above the tabs (0 = none)
--     cursorInset,             -- the cursor opens this far right of the first row's left edge
--     gearSize,
--     fold, slideX,            -- open animation: rows unfold from `fold` share closer; slide in from x
--   },
--   gear = { idle = { r, g, b }, hover = { r, g, b } },
--   NewRow(parent, name, handlers) -> a RowButton with Paint(entry, key), where entry.effect says what the
--                                     food does and entry.detail is only text to show; and with
--                                     Fit(width) -> height, SetSelected(selected) and a Name font string.
--                                     SetSlim(true), before the entry is set, makes it a slim row: a
--                                     small icon and the name on one line, no effect text, lower than
--                                     any full row. SetSlim(false) makes it a full row again.
--   NewTab(parent, onClick, onHover) -> a button with Set(label, count, active)
--   NewPanel(frame) -> optional; a frame behind the list with SetTitle(text)
-- }
local _, ns = ...

local Skins = {}
ns.Skins = Skins

Skins.ORDER = { "blizzlike", "neutral", "hypermodern" }
Skins.DEFAULT = "neutral"
Skins.list = {}

function Skins.Register(key, skin)
	skin.key = key
	Skins.list[key] = skin
end

-- The skin for `key`; unknown keys give the default.
function Skins.Get(key)
	return Skins.list[key] or Skins.list[Skins.DEFAULT]
end

-- The skin to draw for the Options `style`: Blizzlike draws the chosen variant (Options "blizzlikeVariant").
function Skins.ForStyle(style)
	local variant = ns.Options and ns.Options.Get("blizzlikeVariant")
	if style == "blizzlike" and variant and variant ~= "current" then return Skins.Get("blizzlike_" .. variant) end
	return Skins.Get(style)
end
