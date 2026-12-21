local addonName,palette=...
local media="Interface\\AddOns\\"..addonName.."\\Media\\Fog\\"
function palette.addFog(layers,name)
    layers[#layers+1]=palette.winterLayer(media,name.."H02",palette.fog[name])
end
