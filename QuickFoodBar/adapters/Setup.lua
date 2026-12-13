-- Whether the player has a way to open the list yet: a key bound to it, or the action bar macro.
local _, ns = ...

local Setup = {}
ns.Setup = Setup

Setup.BINDING = "CONSUMABLEWHEEL_OPEN"

-- The first key bound to the list, or nil.
function Setup.Key()
	return GetBindingKey(Setup.BINDING)
end

function Setup.HasKey()
	return Setup.Key() ~= nil
end

-- The macro exists (it may be on a bar addon's bar, which the addon cannot see, so existing counts).
function Setup.HasMacro()
	return GetMacroIndexByName(ns.ActionBar.MACRO_NAME) ~= 0
end

function Setup.HasWayToOpen()
	return Setup.HasKey() or Setup.HasMacro()
end

-- Back to a fresh install: unbind every key of the list and delete the action bar macro (which also
-- empties its action bar slots). Returns true, or false and the reason.
function Setup.Reset()
	if InCombatLockdown() then return false, "not in combat" end
	local keys = { GetBindingKey(Setup.BINDING) }
	for _, key in ipairs(keys) do SetBinding(key) end
	if #keys > 0 then SaveBindings(GetCurrentBindingSet()) end
	local index = GetMacroIndexByName(ns.ActionBar.MACRO_NAME)
	if index ~= 0 then DeleteMacro(index) end
	return true
end
