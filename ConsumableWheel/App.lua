-- Use cases: open, close and refresh the wheel. No WoW API; the view is passed in.
--
-- View: { Render(entries, category), Show(), Hide(), IsShown(): boolean }
local _, ns = ...

local App = {}
ns.App = App

App.category = ns.Categories.FOOD

function App.Init(view)
	App.view = view
end

function App.Entries()
	return ns.Inventory.Collect(ns.Bags.Scan(), App.category)
end

function App.Refresh()
	App.view:Render(App.Entries(), App.category)
end

function App.Open()
	App.Refresh()
	App.view:Show()
end

function App.Close()
	App.view:Hide()
end

-- Hold the key to show the wheel; release it to hide.
function App.OnBinding(keystate)
	if keystate == "up" then
		App.Close()
	else
		App.Open()
	end
end

function App.OnBagsChanged()
	if App.view:IsShown() then App.Refresh() end
end
