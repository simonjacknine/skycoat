local addonName, palette = ...
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\PlayerFrame\\Surface\\"
local function path(name)
    return media .. name .. ".tga"
end

-- Extend the five existing covers in place. The exporter maps identical S04
-- remnants to a shared file. Fully grown and just-released poses stay intact.
local data = palette.surface
for index, cover in ipairs(palette.playerSnow) do
    local source = data.snow[index]
    for phase=1,#cover.thaw-1 do cover.thaw[phase]=path(source.thaw[phase]) end
    for i,stage in ipairs(cover.fracture.stages) do
        for phase=1,stage.phase-1 do stage.after[phase]=path(source.after[i][phase]) end
    end
end

function palette.attachSurface(layers)
    layers[#layers+1]=palette.surfaceLayer(path,data.film,"rainfilm")
    layers[#layers+1]=palette.surfaceLayer(path,data.glaze,"glaze")
    layers[#layers+1]=palette.icePlate(path,data.plate)
end
