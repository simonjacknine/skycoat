-- LoadWith and the palette package have independent load order. Defer the
-- authored banks until the v1 registration gets its shared palette tools.
local _, adapter=...
for name,value in pairs(assert(SkycoatWeatherProfiles.GetLayoutTools(1))) do
    adapter[name]=value
end

local factories={}
function adapter.onPalettes(factory)
    factories[#factories+1]=factory
end

function adapter.preparePalettes(ctx)
    local tools=ctx.tools
    for name,value in pairs(tools) do adapter[name]=value end
    adapter.unitShapes={rails=tools.rails}
    for _,factory in ipairs(factories) do factory() end
    factories=nil
    return adapter.profiles
end

function adapter.registerClassic(layers)
    adapter.configureRows(layers)
    adapter.unitShapes.classic=layers
end

function adapter.registerElite(shapes)
    for _,layers in pairs(shapes) do adapter.configureRows(layers) end
    adapter.unitShapes.elite=shapes
end

function adapter.registerPortrait(radius,arc,flat,glass)
    adapter.configureRows(arc)
    adapter.configureRows(flat)
    adapter.configureRows(glass)
    adapter.unitShapes.portrait={radius=radius,arc=arc,flat=flat,glass=glass}
end
