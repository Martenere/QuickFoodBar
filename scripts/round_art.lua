-- Makes the rounded-rectangle art Chrome.Round draws: QuickFoodBar/media/round-<r>.tga for each
-- radius r, white with a smooth alpha edge, (2r + 1) texels square. The corners are r texels and
-- the one texel between them stretches, so on a pixel layer a texel is a screen pixel.
-- Usage (from the repo root): lua5.1 scripts/round_art.lua
local MAX_RADIUS = 12
local SAMPLES = 16 -- per texel side
local OUT = "QuickFoodBar/media/"

-- The share of texel (x, y) that lies inside the shape, 0..255.
local function Alpha(x, y, r)
	local inside = 0
	for sy = 1, SAMPLES do
		for sx = 1, SAMPLES do
			local px, py = x + (sx - 0.5) / SAMPLES, y + (sy - 0.5) / SAMPLES
			-- Distance to the square between the four corner centres.
			local dx = math.max(r - px, 0, px - (r + 1))
			local dy = math.max(r - py, 0, py - (r + 1))
			if dx * dx + dy * dy <= r * r then inside = inside + 1 end
		end
	end
	return math.floor(inside / (SAMPLES * SAMPLES) * 255 + 0.5)
end

for r = 1, MAX_RADIUS do
	local size = 2 * r + 1
	-- Uncompressed 32-bit TGA: an 18-byte header, then blue, green, red, alpha per texel.
	local bytes = { string.char(0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, size, 0, size, 0, 32, 8) }
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			bytes[#bytes + 1] = string.char(255, 255, 255, Alpha(x, y, r))
		end
	end
	local path = OUT .. "round-" .. r .. ".tga"
	local file = assert(io.open(path, "wb"))
	file:write(table.concat(bytes))
	file:close()
	print(path)
end
