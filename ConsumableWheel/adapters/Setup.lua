-- Whether the player has a way to open the list yet: a key bound to it, or the action bar macro.
local _, ns = ...

local Setup = {}
ns.Setup = Setup

Setup.BINDING = "CONSUMABLEWHEEL_OPEN"

function Setup.HasKey()
	return GetBindingKey(Setup.BINDING) ~= nil
end

-- The macro exists (it may be on a bar addon's bar, which the addon cannot see, so existing counts).
function Setup.HasMacro()
	return GetMacroIndexByName(ns.ActionBar.MACRO_NAME) ~= 0
end

function Setup.HasWayToOpen()
	return Setup.HasKey() or Setup.HasMacro()
end
