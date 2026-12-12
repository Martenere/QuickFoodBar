-- Atlas lookup. Some Blizzard atlases do not exist on every client.
local _, ns = ...

local Atlas = {}
ns.Atlas = Atlas

function Atlas.Exists(name)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil or false
end
