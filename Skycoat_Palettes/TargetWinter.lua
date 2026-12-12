local addonName, palette = ...
local data=palette.targetWinter
local media="Interface\\AddOns\\" .. addonName .. "\\Media\\Target\\PortraitOnC60\\"
local layers,foot=palette.winterLayers(media,data)

-- Only the normal native frame has a measured contour. The other sheets
-- and boss ornaments resolve to independent IDs in ProfileTarget.lua.
SkycoatWeatherProfiles.RegisterProfile("target",data.profile,{
    width=194,height=68,layers=layers,targetFoot=foot,atContainerLevel=true,
    snowCoverSalt=data.snowCoverSalt,
})
