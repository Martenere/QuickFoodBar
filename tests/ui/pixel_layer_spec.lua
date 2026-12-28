local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")
local Food = require("tests.helpers.food")

-- Round art (key caps, chips) is drawn texel to pixel, so it must sit on whole screen pixels at any
-- screen and UI scale. A unit is a pixel only by chance: 1 unit = scale * screen height / 768 pixels.
local SCREENS = {
	{ name = "one pixel per unit", pixels = { 1366, 768 }, scale = 1 },
	{ name = "1080p at a UI scale of 0.83", pixels = { 2580, 1080 }, scale = 0.83 },
	{ name = "4K at the smallest UI scale", pixels = { 3840, 2160 }, scale = 0.64 },
	{ name = "1080p at the largest UI scale", pixels = { 1920, 1080 }, scale = 1.15 },
}
local SPOT = { 100.37, 400.81 } -- where the client put a parent: no whole number of pixels

local function IsWhole(v)
	return math.abs(v - math.floor(v + 0.5)) < 1e-6
end

for _, screen in ipairs(SCREENS) do
	describe("on " .. screen.name, function()
		local ns, pixelsPerUnit

		before_each(function()
			FakeUI.Install({ pixels = screen.pixels })
			UIParent:SetScale(screen.scale)
			pixelsPerUnit = screen.scale * screen.pixels[2] / 768
			ns = Addon.Load(Addon.WithEffects({ "Options", "Tween", "Chrome", "RowButton", "Skins", "Neutral", "Hypermodern" }))
			ns.Player = { FullColor = function(_, normal) return normal end }
		end)

		after_each(function() FakeUI.Uninstall() end)

		-- The layer's left and top edge in screen pixels, from where its parent is.
		local function Edges(layer)
			local parent, point = layer:GetParent(), layer.points[1]
			local x = (parent.screen[1] + parent:GetWidth() / 2) * pixelsPerUnit + point.x
			local y = (parent.screen[2] - parent:GetHeight() / 2) * pixelsPerUnit + point.y
			return x - layer:GetWidth() / 2, y + layer:GetHeight() / 2
		end

		local function Row(key)
			return ns.Skins.Get(key).NewRow(CreateFrame("Frame", nil, UIParent), "TestPixel" .. key .. "Row",
				{ OnClick = function() end, OnEnter = function() end, OnLeave = function() end })
		end

		it("a pixel layer counts in screen pixels and tells its fit how many go in a unit", function()
			local parent, told = CreateFrame("Frame", nil, UIParent), nil
			local layer = ns.Chrome.PixelLayer(parent, function(_, k)
				told = k
				return 5, 7
			end)
			FakeUI.Update()
			assert.is_true(math.abs(layer:GetEffectiveScale() * screen.pixels[2] / 768 - 1) < 1e-6)
			assert.is_true(math.abs(told - pixelsPerUnit) < 1e-6)
			assert.same({ 5, 7 }, { layer:GetWidth(), layer:GetHeight() })
		end)

		it("a pixel layer sits on whole pixels, within half a pixel of its parent's middle", function()
			local parent = CreateFrame("Frame", nil, UIParent)
			parent:SetSize(17, 17)
			local layer = ns.Chrome.PixelLayer(parent, function() return 5, 8 end)
			for _, spot in ipairs({ SPOT, { SPOT[1] + 0.21, SPOT[2] - 3.4 } }) do -- it follows a parent that moves
				parent.screen = spot
				FakeUI.Update()
				local left, top = Edges(layer)
				assert.is_true(IsWhole(left) and IsWhole(top))
				assert.is_true(math.abs(layer.points[1].x) <= 0.5 and math.abs(layer.points[1].y) <= 0.5)
			end
		end)

		it("a pixel layer keeps its size while the client reports no screen", function()
			local parent = CreateFrame("Frame", nil, UIParent)
			local layer = ns.Chrome.PixelLayer(parent, function(_, k) return 10 * k, 10 * k end)
			FakeUI.Update()
			local width, scale = layer:GetWidth(), layer:GetEffectiveScale()
			FakeUI.pixels = { 0, 0 } -- what the client says for a moment while the display mode changes
			FakeUI.Update()
			assert.same({ width, scale }, { layer:GetWidth(), layer:GetEffectiveScale() })
		end)

		it("the Neutral key cap puts a 1 left of where it puts other digits: its font draws the 1 to the right", function()
			local function DigitLeft(name, key)
				local row = ns.Skins.Get("neutral").NewRow(CreateFrame("Frame", nil, UIParent), name,
					{ OnClick = function() end, OnEnter = function() end, OnLeave = function() end })
				row:SetEntry(Food.Entry(ns, { itemID = 7, name = "Roasted Quail", count = 1, quality = 1 },
					{ restores = { Food.Health(2584) } }), key)
				FakeUI.Update()
				return row.Key.points[1].x, row.Key:GetParent():GetWidth()
			end
			local one, oneCap = DigitLeft("TestPixelOneRow", "1")
			local two, twoCap = DigitLeft("TestPixelTwoRow", "2")
			assert.equals(twoCap, oneCap)
			assert.is_true(IsWhole(one) and one <= two - 1)
		end)

		it("the Neutral key cap gives its digit the same room on both sides", function()
			local row = Row("neutral")
			row:SetEntry(Food.Entry(ns, { itemID = 7, name = "Roasted Quail", count = 1, quality = 1 },
				{ restores = { Food.Health(2584) } }), "2")
			row.KeyCap.screen = SPOT
			FakeUI.Update()
			local cap, digit = row.Key:GetParent(), row.Key.points[1]
			assert.is_true(IsWhole(cap:GetWidth()) and IsWhole(digit.x))
			assert.equals(digit.x, cap:GetWidth() - digit.x - row.Key:GetStringWidth())
			local left, top = Edges(cap)
			assert.is_true(IsWhole(left) and IsWhole(top))
		end)

		it("a Hypermodern chip is whole pixels and holds its text", function()
			local row = Row("hypermodern")
			row:SetEntry(Food.Entry(ns, { itemID = 5, name = "Biscuit" },
				{ restores = { Food.Health(2584), Food.Mana(4240) } }), nil)
			row:Fit(ns.Skins.Get("hypermodern").metrics.rowWidth)
			for _, chip in ipairs(row.chips) do chip.screen = SPOT end
			FakeUI.Update()
			for _, chip in ipairs(row.chips) do
				local box, text = chip.Text:GetParent(), chip.Text.points[1]
				assert.is_true(IsWhole(box:GetWidth()) and IsWhole(box:GetHeight()) and IsWhole(text.x))
				assert.is_true(math.abs(box:GetWidth() - chip:GetWidth() * pixelsPerUnit) <= 0.5)
				assert.is_true(text.x > 0 and text.x + chip.Text:GetStringWidth() < box:GetWidth())
			end
		end)
	end)
end

-- The release holds what git holds: a missing or stale art file shows as a cap or chip with no fill.
describe("round art", function()
	after_each(function() FakeUI.Uninstall() end)

	it("has a file of the right size for every radius Chrome can ask for", function()
		FakeUI.Install()
		local ns = Addon.Load({ "Chrome" })
		for radius = 1, ns.Chrome.MAX_RADIUS do
			local file = io.open(Addon.ROOT .. "media/round-" .. radius .. ".tga", "rb")
			assert.truthy(file, "no art for radius " .. radius .. ": run scripts/round_art.lua")
			local bytes = file:seek("end")
			file:close()
			local side = 2 * radius + 1 -- the corners and one texel between them
			assert.equals(18 + 4 * side * side, bytes) -- header, then four bytes per texel
		end
	end)
end)
