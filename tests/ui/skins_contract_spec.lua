local Addon = require("tests.helpers.addon")
local FakeUI = require("tests.helpers.fakeui")
local Food = require("tests.helpers.food")

-- Every skin must keep this contract (see ui/skins/Skins.lua). The list view uses nothing else, so
-- a skin that passes works with the view, and view changes cannot break a skin.
local METRICS = { "rowWidth", "rowGap", "keySpace", "tabHeight", "tabGap", "tabsGap", "inset", "titleHeight",
	"cursorInset", "gearSize", "fold", "slideX" }

describe("skin contract", function()
	local ns, ENTRY, BONUS, LONG

	before_each(function()
		FakeUI.Install()
		ns = Addon.Load(Addon.WithEffects({ "Options", "Chrome", "RowButton", "Skins",
			"Neutral", "Blizzlike", "Hypermodern" }))
		ns.Player = { FullColor = function(_, normal) return normal end }
		ENTRY = Food.Entry(ns, { itemID = 7, name = "Roasted Quail", count = 20, quality = 1 },
			{ restores = { Food.Health(2584, 30) } })
		BONUS = Food.Entry(ns, { itemID = 8, name = "Spiced Wolf Meat" }, { restores = { Food.Health(72, 18) },
			buffs = { { stat = "agility", amount = 1, sign = 1, unit = "flat", group = 1 } }, xp = { percent = 5 } })
		LONG = Food.Entry(ns, { itemID = 9, name = "Specklefin Feast" },
			{ text = string.rep("Serve a delicious feast that lasts for 3 min. ", 6) })
	end)

	after_each(function() FakeUI.Uninstall() end)

	it("registers every style the settings offer", function()
		local options = Addon.Load({ "Options" }).Options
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
					local both = Food.Entry(ns, { itemID = 5, name = "Biscuit" },
						{ restores = { Food.Health(2584), Food.Mana(4240) } })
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
				local food = Food.Entry(ns, { itemID = 1, name = "Bread", quality = 1, dimWhenFull = true },
					{ restores = { Food.Health(72) } })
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

			it("makes a slim row: lower than the full row, as wide, with the name, and full again", function()
				local row, width = Row(), skin.metrics.rowWidth
				row:SetEntry(ENTRY, "1")
				local full = row:Fit(width)
				row:SetSlim(true)
				row:SetEntry(ENTRY, "1")
				local slim = row:Fit(width)
				assert.truthy(slim > 0 and slim < full)
				assert.equals(slim, row:GetHeight())
				assert.equals(width, row:GetWidth())
				assert.equals(ENTRY.name, row.Name:GetText())
				assert.is_true(row.Name:IsOwnShown())
				assert.equals("item:7", row:GetAttribute("item"))
				row:SetSelected(true)
				row:SetSelected(false)
				row:SetSlim(false)
				row:SetEntry(ENTRY, "1")
				assert.equals(full, row:Fit(width))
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

describe("a buff row whose effect is active, in every skin", function()
	local Buffs = require("tests.helpers.buffs")
	local ns, parent

	before_each(function()
		FakeUI.Install()
		ns = Addon.Load(Addon.WithEffects({ "Options", "BuffItems", "Categories", "Chrome", "RowButton", "Skins",
			"Neutral", "Blizzlike", "Hypermodern" }))
		ns.Player = { FullColor = function(_, normal) return normal end }
		parent = CreateFrame("Frame", nil, UIParent)
	end)

	after_each(function() FakeUI.Uninstall() end)

	-- What the row shows and does for an entry of `category` with `fields`, per skin and category.
	local function Each(fn)
		for _, key in ipairs(ns.Skins.ORDER) do
			local row = ns.Skins.Get(key).NewRow(parent, "TestActive" .. key .. "Row",
				{ OnClick = function() end, OnEnter = function() end, OnLeave = function() end })
			for _, category in ipairs(Buffs.Categories(ns)) do
				fn(function(fields)
					row:SetEntry(Buffs.Entry(category, 7, fields), "1")
					local attributes = {}
					for k, v in pairs(row.attributes) do attributes[k] = v end
					return { name = row.Name.textColor, icon = row.Icon.vertexColor, attributes = attributes }
				end, key .. " " .. category.key)
			end
		end
	end

	it("paints name and icon in another colour than when it is not active", function()
		Each(function(Painted, what)
			local plain, active = Painted({ dimWhenFull = true }), Painted({ dimWhenFull = true, active = true })
			assert.is_false(table.concat(plain.name, ",") == table.concat(active.name, ","), what)
			assert.is_false(table.concat(plain.icon, ",") == table.concat(active.icon, ","), what)
		end)
	end)

	it("paints it as any other row when the player turned the grey off", function()
		Each(function(Painted, what)
			local plain, active = Painted({ dimWhenFull = false }), Painted({ dimWhenFull = false, active = true })
			assert.same(plain.name, active.name, what)
			assert.same(plain.icon, active.icon, what)
		end)
	end)

	it("uses the item the same way, grey or not", function()
		Each(function(Painted, what)
			assert.same(Painted({ dimWhenFull = true }).attributes, Painted({ dimWhenFull = true, active = true }).attributes, what)
		end)
	end)
end)
