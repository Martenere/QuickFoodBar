local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")

-- Every skin must keep this contract (see ui/skins/Skins.lua). The list view uses nothing else, so
-- a skin that passes works with the view, and view changes cannot break a skin.
local METRICS = { "rowWidth", "rowGap", "keySpace", "tabHeight", "tabGap", "tabsGap", "inset", "titleHeight",
	"cursorInset", "gearSize", "fold", "slideX" }

local ENTRY = { itemID = 7, name = "Roasted Quail", icon = 1, count = 20, quality = 1, detail = "2584 HP (86/s)",
	resource = "health", kind = "food" }
local BONUS = { itemID = 8, name = "Spiced Wolf Meat", icon = 1, count = 1, detail = "72 HP (4/s) · +1 Agi · +5% XP",
	bonus = true, kind = "food" }
local LONG = { itemID = 9, name = "Specklefin Feast", icon = 1, count = 1,
	detail = string.rep("Serve a delicious feast that lasts for 3 min. ", 6), kind = "food" }

describe("skin contract", function()
	local ns

	before_each(function()
		FakeUI.Install()
		ns = Addon.Load({ "core/Options.lua", "ui/Chrome.lua", "ui/RowButton.lua", "ui/skins/Skins.lua",
			"ui/skins/Neutral.lua", "ui/skins/Blizzlike.lua", "ui/skins/Hypermodern.lua" })
		ns.Player = { FullColor = function(_, normal) return normal end }
	end)

	after_each(function() FakeUI.Uninstall() end)

	it("registers every style the settings offer", function()
		local options = Addon.Load({ "core/Options.lua" }).Options
		for key in pairs(options.CHOICES.style) do assert.truthy(ns.Skins.list[key]) end
		assert.equals(#ns.Skins.ORDER, 3)
	end)

	for _, key in ipairs({ "blizzlike", "neutral", "hypermodern" }) do
		describe(key, function()
			local skin, parent, clicks

			before_each(function()
				skin = ns.Skins.Get(key)
				parent = CreateFrame("Frame", nil, UIParent)
				clicks = 0
			end)

			local function Row()
				return skin.NewRow(parent, "Test" .. key .. "Row", { OnClick = function() clicks = clicks + 1 end,
					OnEnter = function() end, OnLeave = function() end })
			end

			it("has a label, gear colours and every metric", function()
				assert.equals(key, skin.key)
				assert.truthy(skin.label)
				assert.equals(3, #skin.gear.idle)
				assert.equals(3, #skin.gear.hover)
				for _, name in ipairs(METRICS) do assert.equals("number", type(skin.metrics[name])) end
				assert.equals("boolean", type(skin.metrics.keyOutside))
			end)

			it("makes rows that keep the secure behaviour", function()
				local row = Row()
				row:SetEntry(ENTRY, "1")
				assert.equals("SecureActionButtonTemplate", row.template)
				assert.equals("item", row:GetAttribute("type1"))
				assert.equals("item:7", row:GetAttribute("item"))
				assert.same({ "LeftButtonUp" }, row.clicks)
				row:SetRightClickCloses(true)
				assert.same({ "LeftButtonUp", "RightButtonUp" }, row.clicks)
				FakeUI.Run(row, "PostClick")
				assert.equals(1, clicks)
			end)

			it("paints the name and fits any effect text to the row width", function()
				local row = Row()
				for _, entry in ipairs({ ENTRY, BONUS, LONG }) do
					row:SetEntry(entry, nil)
					assert.equals(entry.name, row.Name:GetText())
					local height = row:Fit(skin.metrics.rowWidth)
					assert.truthy(height > 0)
					assert.equals(skin.metrics.rowWidth, row:GetWidth())
					assert.equals(height, row:GetHeight())
				end
				row:SetEntry(LONG, nil)
				local long = row:Fit(skin.metrics.rowWidth)
				row:SetEntry(ENTRY, nil)
				assert.truthy(long > row:Fit(skin.metrics.rowWidth)) -- long text grows the row
			end)

			if key == "hypermodern" then
				it("rounds icons with a separate mask texture, so the icon crop cannot distort it", function()
					local row = Row()
					assert.equals(1, #row.Icon.masks)
					assert.is_true(row.Icon.masks[1] == row.IconMask)
					assert.is_nil(row.Icon.mask)
				end)

				it("always puts the effect chips under the name", function()
					local row = Row()
					for _, entry in ipairs({ ENTRY, BONUS }) do
						row:SetEntry(entry, nil)
						row:Fit(skin.metrics.rowWidth)
						local name, chip = row.Name.points[1], row.chips[1].points[1]
						assert.equals("TOPLEFT", name.point)
						assert.equals("TOPLEFT", chip.point)
						assert.truthy(chip.y < name.y) -- lower on screen
					end
				end)
			end

			if key == "hypermodern" then
				it("fills health chips green and mana chips blue, grey when that resource is full", function()
					local full = {}
					ns.Player.FullColor = function(resource, normal, fullColor)
						return full[resource] and fullColor or normal
					end
					local row = Row()
					local both = { itemID = 5, name = "Biscuit", icon = 1, count = 1, detail = "2584 HP · 4240 MP", kind = "food" }
					row:SetEntry(both, nil)
					local health, mana = row.chips[1].Bg[1].vertexColor, row.chips[2].Bg[1].vertexColor
					assert.truthy(health[2] > health[1] and health[2] > health[3]) -- green
					assert.truthy(mana[3] > mana[1]) -- blue
					full.health, full.mana = true, true
					row:SetEntry(both, nil)
					health, mana = row.chips[1].Bg[1].vertexColor, row.chips[2].Bg[1].vertexColor
					assert.same(health, mana) -- both the same grey
					assert.truthy(math.abs(health[1] - health[2]) < 0.05)
				end)
			end

			it("greys name and icon of a health/mana-only item while that is full, if asked", function()
				local full = false
				ns.Player.FullColor = function(_, normal, fullColor) return full and fullColor or normal end
				local row = Row()
				local function Grey(c) return math.abs(c[1] - c[2]) < 0.01 and math.abs(c[2] - c[3]) < 0.01 and c[1] < 0.6 end
				local food = { itemID = 1, name = "Bread", icon = 1, count = 1, quality = 1, detail = "72 HP",
					resource = "health", dimWhenFull = true }
				row:SetEntry(food, nil)
				assert.is_false(Grey(row.Name.textColor))
				full = true
				row:SetEntry(food, nil)
				assert.is_true(Grey(row.Name.textColor))
				assert.is_true(Grey(row.Icon.vertexColor))
				food.dimWhenFull = false
				row:SetEntry(food, nil)
				assert.is_false(Grey(row.Name.textColor))
				assert.same({ 1, 1, 1 }, row.Icon.vertexColor)
				row:SetEntry(BONUS, nil) -- food with a buff never greys
				assert.same({ 1, 1, 1 }, row.Icon.vertexColor)
			end)

			it("lights and unlights a row", function()
				local row = Row()
				row:SetEntry(ENTRY, "2")
				row:Fit(skin.metrics.rowWidth)
				row:SetSelected(true)
				row:SetSelected(false)
			end)

			it("makes tabs that size to their text and call back on click and hover", function()
				local clicked, hovered = 0, 0
				local tab = skin.NewTab(parent, function() clicked = clicked + 1 end, function() hovered = hovered + 1 end)
				tab:Set("Food", 4, true)
				assert.truthy(tab:GetWidth() > 0)
				assert.truthy(tab:GetHeight() > 0 and tab:GetHeight() <= skin.metrics.tabHeight)
				FakeUI.Run(tab, "OnClick")
				FakeUI.Run(tab, "OnEnter")
				FakeUI.Run(tab, "OnLeave")
				tab:Set("All", nil, false)
				assert.equals(1, clicked)
				assert.equals(1, hovered)
			end)

			it("makes a panel with a title, if it has one", function()
				if not skin.NewPanel then return end
				local panel = skin.NewPanel(parent)
				panel:SetTitle("Food & Drink")
			end)
		end)
	end
end)
