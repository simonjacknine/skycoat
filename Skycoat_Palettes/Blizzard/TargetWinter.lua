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

-- Place blowing snow just below the final meltwater layer.
palette.addWinds(layers,"Target",false,#layers)
palette.addSand(layers,"Target")
palette.addFog(layers,"Target")
palette.addRain(layers,"Target",1)
-- Deposits stay on the rim. Only the falling grains reach the aura row.
foot.runoff="hide"
foot.sand="still"
local rare="UI-HUD-UnitFrame-Target-Rare-PortraitOn"
local layouts={
    gold=data.profile.."-Boss-Gold",winged=data.profile.."-Boss-Gold-Winged",
    silver=rare.."-Boss-Rare-Silver-Winged",rareWinged=rare.."-Boss-Gold-Winged",
}
palette.RegisterProfile("target",data.profile,{
    layoutID=data.profile,alternateLayout=layouts.gold,
    targetCanvas=true,width=194,height=68,layers=layers,variants=variants,targetFoot=foot,atContainerLevel=true,
    immersive=palette.interior("target"), unitFace=true, snowContinuity=true,
    snowCoverSalt=data.snowCoverSalt,
})

-- All ornaments share one padded C60 grid. Only their passive material
-- banks change in combat. The ordinary round portrait has a separate panel.
local function phases(shape,id,count)
    if not id then return end
    local paths={}
    for i=1,count do paths[i]=media.."Elite\\"..shape..id.."V01P"..i..".tga" end
    return paths
end

local function material(class,id,count,wet)
    local banks={}
    for shape in pairs(layouts) do
        banks[shape]={phases=phases(shape,id,count),thaw=phases(shape,wet,count)}
    end
    return function(shape)
        return {class=class,point="TOPLEFT",relativePoint="TOPLEFT",x=-12,y=32,width=256,height=128,
            phases=banks[shape].phases,thaw=banks[shape].thaw,contours=banks}
    end
end

local contacts={material("rainfilm","R03",4),material("ice","I01",6),
    material("sand","D02",8,"D03"),material("snow","S02",10)}
-- Keep air, portrait glass and the unchanged lower ledge. Round-rim
-- deposits, slides and spills do not fit the dragon's silhouette.
local shared={snowfall=true,snowdrift=true,wind=true,icewind=true,fog=true,lightning=true,
    rain=true,storm=true,icefringe=true,icicle=true,icechips=true,meltwater=true}
for shape,layout in pairs(layouts) do
    local rows={}
    for _,contact in ipairs(contacts) do rows[#rows+1]=contact(shape) end
    for _,layer in ipairs(layers) do
        -- Limit drops to the straight lower rail ending at x=134.
        local rail=layer.class=="runoff" and layer.y<=-50 and layer.x+layer.width<=134
        if rail or shared[layer.class] or layer.class=="sandstorm" and layer.loop and not layer.loop.support then
            rows[#rows+1]=layer
        end
    end
    palette.RegisterProfile("target",layout,{
        layoutID=layout,alternateLayout=data.profile,contour=shape,contourLayouts=layouts,
        targetCanvas=true,width=194,height=68,layers=rows,variants=variants,targetFoot=foot,atContainerLevel=true,
        unitFace=true,snowCoverSalt=data.snowCoverSalt,
    })
end
