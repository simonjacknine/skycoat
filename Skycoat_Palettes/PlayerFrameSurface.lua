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
    local split=cover.fracture
    split.rebuild={}
    for i,name in ipairs(source.rebuild) do split.rebuild[i]=path(name) end
    for i,stage in ipairs(split.stages) do
        for phase=1,stage.phase-1 do stage.after[phase]=path(source.after[i][phase]) end
        -- New material can thicken the surviving shoulder before the
        -- lip seals. All mature poses use the same validated cut.
        for j=i+1,#split.stages do
            local later=split.stages[j]
            stage.after[later.phase]=later.rest
        end
    end
end

function palette.attachSurface(layers)
    layers[#layers+1]=palette.surfaceLayer(path,data.film,"rainfilm")
    layers[#layers+1]=palette.surfaceLayer(path,data.glaze,"glaze")
    layers[#layers+1]=palette.icePlate(path,data.plate)
end
