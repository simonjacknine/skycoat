local addonName, palette = ...
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\PlayerFrame\\Surface\\"
local function path(name)
    return media .. name .. ".tga"
end

-- R05 owns the thaw and repair banks. Multiple fractures can share the
-- same wet pose, so use the explicit paths from the surface exporter.
local function paths(names)
    local result={}
    for i,name in ipairs(names) do result[i]=path(name) end
    return result
end

local data = palette.surface
for index, cover in ipairs(palette.playerSnow) do
    local source = data.snow[index]
    cover.thaw=paths(source.thaw)
    cover.thaw[#cover.phases]=cover.phases[#cover.phases]
    local split=cover.fracture
    split.rebuild=paths(source.rebuild)
    for i,stage in ipairs(split.stages) do
        stage.after=paths(source.after[i])
        -- At and above the release phase use the dry remnant for each
        -- mature phase, keeping the cut until the repair sequence starts.
        for j=i,#split.stages do
            local later=split.stages[j]
            stage.after[later.phase]=later.rest
        end
    end
end

function palette.attachSurface(layers)
    layers[#layers+1]=palette.surfaceLayer(path,data.glaze,"glaze")
    layers[#layers+1]=palette.icePlate(path,data.plate)
end
