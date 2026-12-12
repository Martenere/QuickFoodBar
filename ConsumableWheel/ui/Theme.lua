-- Visual styles of the list (Options "style"). Data only: rows, tabs, key caps and the gear read
-- their colours and shapes from the active theme. Colours are { r, g, b } or { r, g, b, a }.
--   neutral      Dark warm brown with Blizzard gold (the original look).
--   blizzlike    Like Blizzard's own panels: tooltip black, silver rims, the quest log's blue
--                highlight, grey action bar hotkeys.
--   hypermodern  Flat near-black, no gradients or rims, one cyan accent, underlined tabs.
local _, ns = ...

local Theme = {}
ns.Theme = Theme

local G = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
local GOLD = { G.r, G.g, G.b }
local CYAN = { 0.3, 0.8, 1 }

Theme.ORDER = { "blizzlike", "neutral", "hypermodern" }

Theme.list = {
	neutral = {
		label = "Neutral",
		rowBg = { 0.08, 0.06, 0.04, 0.55 },
		glow = { color = GOLD, alpha = 0.3 }, -- gradient from the left edge
		accent = GOLD, accentWidth = 2,
		iconEdge = { 0, 0, 0, 0.9 },
		nameCommon = GOLD,
		key = { radius = 3, fill = { 0.07, 0.06, 0.05 }, rim = { 0.27, 0.25, 0.22 }, rimLit = { GOLD[1] * 0.9, GOLD[2] * 0.9, GOLD[3] * 0.9 },
			text = { 0.8, 0.8, 0.78 }, textLit = GOLD },
		tab = { underline = false, bottom = { 0.06, 0.045, 0.03, 0.92 }, top = { 0.17, 0.13, 0.08, 0.92 },
			edgeOn = { 0.79, 0.64, 0.15, 1 }, edgeOff = { 0.29, 0.23, 0.12, 1 }, edgeHover = { 0.48, 0.38, 0.19, 1 },
			textOn = GOLD, textOff = { 0.78, 0.70, 0.48 } },
		gear = { idle = { 0.8, 0.8, 0.8 }, hover = GOLD },
	},
	blizzlike = {
		label = "Blizzlike",
		rowBg = { 0, 0, 0, 0.72 },
		glow = { texture = "Interface\\QuestFrame\\UI-QuestTitleHighlight", alpha = 0.9 }, -- additive
		accent = nil, accentWidth = 0,
		iconEdge = { 0, 0, 0, 1 },
		nameCommon = GOLD,
		key = { radius = 0, fill = { 0.04, 0.04, 0.04 }, rim = { 0.42, 0.42, 0.42 }, rimLit = { 0.85, 0.85, 0.85 },
			text = { 0.6, 0.6, 0.6 }, textLit = { 1, 1, 1 } },
		tab = { underline = false, bottom = { 0, 0, 0, 0.85 }, top = { 0.12, 0.12, 0.12, 0.85 },
			edgeOn = { GOLD[1], GOLD[2], GOLD[3], 1 }, edgeOff = { 0.4, 0.4, 0.4, 1 }, edgeHover = { 0.7, 0.7, 0.7, 1 },
			textOn = GOLD, textOff = { 0.75, 0.75, 0.75 } },
		gear = { idle = { 1, 1, 1 }, hover = GOLD },
	},
	hypermodern = {
		label = "Hypermodern",
		rowBg = { 0.02, 0.02, 0.03, 0.82 },
		glow = { color = CYAN, alpha = 0.18 },
		accent = CYAN, accentWidth = 3,
		iconEdge = { 0, 0, 0, 0 },
		nameCommon = { 1, 1, 1 },
		key = { radius = 4, fill = { 0.13, 0.13, 0.15 }, rim = { 0.13, 0.13, 0.15 }, rimLit = CYAN,
			text = { 0.65, 0.65, 0.7 }, textLit = { 1, 1, 1 } },
		tab = { underline = true, bottom = { 0, 0, 0, 0 }, top = { 0, 0, 0, 0 },
			edgeOn = { 0, 0, 0, 0 }, edgeOff = { 0, 0, 0, 0 }, edgeHover = { 0, 0, 0, 0 },
			textOn = { 1, 1, 1 }, textOff = { 0.55, 0.55, 0.6 }, lineOn = CYAN, lineHover = { 0.4, 0.4, 0.45 } },
		gear = { idle = { 0.55, 0.55, 0.6 }, hover = CYAN },
	},
}

Theme.DEFAULT = "neutral"

-- The theme for `key`; unknown keys give the default.
function Theme.Get(key)
	return Theme.list[key] or Theme.list[Theme.DEFAULT]
end
