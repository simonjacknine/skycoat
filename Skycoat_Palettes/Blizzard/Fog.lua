local addonName,palette=...
local media="Interface\\AddOns\\"..addonName.."\\Media\\Fog\\"
local function fog(name)
    return palette.winterLayer(media,name.."H02",palette.fog[name],nil,"Fog")
end

function palette.addFog(layers,name)
    local layer=fog(name)
    layers[#layers+1]=layer
    return layer
end

function palette.addBarFog(layers,name,bar)
    layers[#layers+1]=palette.barAirLayer(fog,name,bar)
end
