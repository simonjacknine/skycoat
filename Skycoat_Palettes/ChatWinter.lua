local addonName, palette = ...
local data=palette.chatWinter
local media="Interface\\AddOns\\" .. addonName .. "\\Media\\Chat\\"
local normal={width=data.width,height=data.height,layers={},chatExterior=true}
local typing={width=data.width,height=data.height,layers={},chatExterior=true}

-- Insert the film beneath the droplets and the gust beneath the slides.
local layers,typingLayers=normal.layers,typing.layers
local filmIndex,gustIndex
for _,spec in ipairs(data.layers) do
    if spec.class=="meltwater" then filmIndex=#layers+1 end
    if spec.class=="snowslide" then gustIndex=#layers+1 end
    local row=palette.winterLayer(media,spec.id,spec,nil,"Chat")
    layers[#layers+1]=row
    if not row.loop then typingLayers[#typingLayers+1]=row end
end
palette.addWinds(layers,"Chat",false,gustIndex)
palette.addSand(layers,"Rail")
palette.addRain(layers,"Rail",filmIndex)
palette.addFog(layers,"Chat")

local register=palette.RegisterProfile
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
