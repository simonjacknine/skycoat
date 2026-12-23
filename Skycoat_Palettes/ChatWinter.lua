local addonName, palette = ...
local data=palette.chatWinter
local media="Interface\\AddOns\\" .. addonName .. "\\Media\\Chat\\"
local normal={width=data.width,height=data.height,layers={},chatExterior=true}
local typing={width=data.width,height=data.height,layers={},chatExterior=true}

-- Chat and the upright QuestTargets strip share a contact surface.
-- Insert the film beneath the droplets and the gust beneath the slides.
function palette.addUprightRail(layers,name,typingLayers)
    local quest=name=="NextV"
    local filmIndex,gustIndex
    for _,spec in ipairs(data.layers) do
        if spec.class=="meltwater" then filmIndex=#layers+1 end
        if spec.class=="snowslide" then gustIndex=#layers+1 end
        local row
        if quest and spec.class=="snowfall" then
            row=palette.flurry(name)
        else
            row=palette.winterLayer(media,spec.id,spec)
            if quest then row.x,row.y,row.height=-4,-26,218 end
        end
        layers[#layers+1]=row
        if typingLayers and not row.loop then typingLayers[#typingLayers+1]=row end
    end
    palette.addWinds(layers,name,quest,gustIndex)
    if quest then
        filmIndex=filmIndex+1 -- The compass breeze is drawn first.
    else
        palette.addSand(layers,"Rail")
    end
    palette.addRain(layers,quest and name or "Rail",filmIndex)
    palette.addFog(layers,name)
end

palette.addUprightRail(normal.layers,"Chat",typing.layers)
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
