-- The addon's display name, from the TOC "## Title" (one place to change it).
local addonName, ns = ...

local title = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Title")
ns.TITLE = title or addonName
