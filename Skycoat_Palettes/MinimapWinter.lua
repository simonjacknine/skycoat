local addonName, palette = ...
local data=palette.minimapWinter
local media="Interface\\AddOns\\" .. addonName .. "\\Media\\Minimap\\StandardRing\\"
-- Both anchors use the same draw for the lifetime of a deposit.
local coverSalt=271
local layers=palette.winterLayers(media,data)

-- The rotating pointer and C60 need their own measured artwork.
SkycoatWeatherProfiles.RegisterProfile("minimap","UI-HUD-Minimap-Frame",{
    width=253,height=253,layers=layers,snowCoverSalt=coverSalt,
})

local header=palette.winterLayers(media,data,data.headerOrder)
SkycoatWeatherProfiles.RegisterProfile("minimapHeader","ui-hud-minimap-header-button",{
    width=152,height=23,layers=header,snowCoverSalt=coverSalt,
})
