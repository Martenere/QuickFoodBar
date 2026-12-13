-- The addon's display name, from the TOC "## Title" (one place to change it). The folder name
-- (addonName) stays the internal ID: saved variables, keybinding and frame names use it.
local addonName, ns = ...

local title = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Title")
ns.TITLE = title or addonName
