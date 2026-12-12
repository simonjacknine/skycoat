local addonName, palette = ...
local data=palette.chatWinter
local media="Interface\\AddOns\\" .. addonName .. "\\Media\\Chat\\"
local normal={width=data.width,height=data.height,layers={}}
local typing={width=data.width,height=data.height,layers={}}
for _,spec in ipairs(data.layers) do
    local row=palette.winterLayer(media,spec.id,spec)
    normal.layers[#normal.layers+1]=row
    -- Keep the same deposits on focus. No particle subscribers while typing.
    if not spec.loop then typing.layers[#typing.layers+1]=row end
end

-- Only the measured stock rail is shared. Each window resolves its own
-- focus, dock selection, guards and size, and owns its playback state.
local register=SkycoatWeatherProfiles.RegisterProfile
for id=1,10 do
    local key=id==1 and "chat" or "chat"..id
    for _,layout in ipairs(data.layouts) do
        register(key,layout,normal)
        register(key,layout..data.focusSuffix,typing)
    end
end
