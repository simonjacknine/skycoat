local addonName, palette = ...
local data=palette.targetWinter
local media="Interface\\AddOns\\" .. addonName .. "\\Media\\Target\\PortraitOnC60\\"
local layers,foot=palette.winterLayers(media,data,nil,"Target.PortraitOnC60")
local variants={}
for i,glass in ipairs(palette.portraitFrost.target) do variants[i]={glass} end
-- Use the same texture slot and growth stage even when the lower row is busy.
for _,layer in ipairs(layers) do
    if layer.class=="icefringe" then
        layer.compact=palette.winterLayer(media,"I03Compact",data.layers.I03)
        foot.icefringe="compact"
    end
end

-- Only the normal native frame has a measured contour. The other sheets
-- and boss ornaments resolve to independent IDs in ProfileTarget.lua.
-- Place blowing snow just below the final meltwater layer.
palette.addWinds(layers,"Target",false,#layers)
palette.addSand(layers,"Target")
palette.addFog(layers,"Target")
palette.addRain(layers,"Target",1)
-- Deposits stay on the rim. Only the falling grains reach the aura row.
foot.runoff="hide"
foot.sandstorm="hide"
palette.RegisterProfile("target",data.profile,{
    width=194,height=68,layers=layers,variants=variants,targetFoot=foot,atContainerLevel=true,
    immersive=palette.interior("target"), unitFace=true, snowContinuity=true,
    snowCoverSalt=data.snowCoverSalt,
})
