local addonName, palette = ...
local data=palette.chatWinter
local media="Interface\\AddOns\\" .. addonName .. "\\Media\\Chat\\"
local normal={width=data.width,height=data.height,layers={},chatExterior=true}
local typing={width=data.width,height=data.height,layers={},chatExterior=true}
for _,spec in ipairs(data.layers) do
    local row=palette.winterLayer(media,spec.id,spec)
    if spec.class~="rain" then normal.layers[#normal.layers+1]=row end
    -- Keep the same deposits on focus. No particle subscribers while typing.
    if not spec.loop and spec.class~="rainfilm" then typing.layers[#typing.layers+1]=row end
end

-- Only the measured stock rail is shared. Each window resolves its own
-- focus, dock selection, guards and size, and owns its playback state.
palette.addWinds(normal.layers,"Chat")
-- Wind can sweep the upright trim, but sand only settles on the upper sill.
palette.addSand(normal.layers,"Rail")
palette.addRain(normal.layers,"Rail")
local register=SkycoatWeatherProfiles.RegisterProfile
-- Reuse every phase and movie. Only the overlay's parent changes when the
-- scrolling frame clips its children to the message area.
local function outside(profile)
    return {width=data.width,height=data.height,layers=profile.layers,chatExterior=true,detached=true}
end
local outsideNormal,outsideTyping=outside(normal),outside(typing)
for id=1,10 do
    local key=id==1 and "chat" or "chat"..id
    for _,layout in ipairs(data.layouts) do
        register(key,layout,normal)
        register(key,layout..data.focusSuffix,typing)
        register(key,layout.."-Exterior",outsideNormal)
        register(key,layout..data.focusSuffix.."-Exterior",outsideTyping)
    end
end
