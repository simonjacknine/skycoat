local addonName, palette = ...
local register=palette.RegisterProfile
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local data=palette.trackerWeather

local function trackerLayer(spec)
    return palette.winterLayer(media.."Tracker\\",spec.id,spec)
end

-- Material and motion use the same contact line. Never register the gust
-- separately: the registry replaces the whole profile for a given layout.
local function rails(name,w,h,x,width,top,bottom,scale)
    local layers,gustIndex={}
    local function strip(row,contact)
        row.x,row.width=x,width
        row.y,row.height=row.y*scale-contact,row.height*scale
        layers[#layers+1]=row
    end
    -- Each ledge has its own local film, including the lower tracker rail.
    strip(palette.addRain({},"Ledge")[1],top)
    if top~=bottom then strip(palette.addRain({},"Ledge")[1],bottom) end
    for _,spec in ipairs(data.layers) do
        if spec.class=="meltwater" then gustIndex=#layers+1 end
        if spec.class=="snowfall" and name~="Tracker" then
            layers[#layers+1]=palette.flurry(name)
        else
            strip(trackerLayer(spec),spec.bottom and bottom or top)
        end
        if top~=bottom and spec.class=="ice" then strip(trackerLayer(spec),bottom) end
    end
    palette.addWinds(layers,name,true,gustIndex)
    if name=="Tracker" then palette.addSand(layers,name) end
    palette.addFog(layers,name)
    if name=="Tracker" then palette.addFog(layers,"TrackerLower") end
    palette.addRain(layers,name)
    return {width=w,height=h,layers=layers}
end

local header="UI-QuestTracker-Primary-Objective-Header"
local canvas=data.layers[1]
local tracker=rails("Tracker",data.width,data.height,canvas.x,canvas.width,data.top,data.bottom,1)
tracker.immersive=palette.interior("tracker")
register("tracker",header,tracker)
register("tracker",header.."-C60",tracker)

-- The native background ends three units above the message area. The
-- rest of this canvas is out in the open, behind the chat tabs. Only
-- the translucent Immersive interior extends below this canvas.
local top={width=439,height=32,layers={},chatExterior=true,chatHeader=true,detached=true}
local typing={width=439,height=32,layers={},chatExterior=true,chatHeader=true,detached=true}
top.immersive=palette.interior("chat")
typing.immersive={}
for _,row in ipairs(top.immersive) do
    if not row.loop then typing.immersive[#typing.immersive+1]=row end
end
local function sill(row)
    row.x,row.width=4,419
    local scale=math.min(1,2.75/math.max(1,row.height-row.y))
    row.y,row.height=row.y*scale-(top.height-3),row.height*scale
    top.layers[#top.layers+1]=row
    if not row.loop then typing.layers[#typing.layers+1]=row end
end
sill(palette.addRain({},"Ledge")[1])
local gustIndex
for _,spec in ipairs(data.layers) do
    if spec.class=="meltwater" then gustIndex=#top.layers+1 end
    if spec.class=="snowfall" then
        top.layers[#top.layers+1]=palette.flurry("Sill")
    else
        sill(trackerLayer(spec))
    end
end
local gust=palette.addSillGust(top.layers,gustIndex)
palette.addSand(top.layers,"Sill")
palette.addSand(typing.layers,"Sill",true)
palette.addRain(top.layers,"Sill")
palette.addFog(top.layers,"Sill")
gust.y=gust.height+2-top.height
for id=1,10 do
    local key=id==1 and "chat" or "chat"..id
    for _,layout in ipairs(palette.chatWinter.layouts) do
        register(key,layout.."-Top",top)
        register(key,layout.."-Typing-Top",typing)
    end
end

-- Optional surfaces reuse the straight rails and free-standing sill banks.
palette.trackerRails=rails
function palette.fitSill(x,width)
    local layers={}
    for i,source in ipairs(top.layers) do
        local row={}
        for k,v in pairs(source) do row[k]=v end
        local scale=width/source.width
        row.x,row.width=x,width
        row.y,row.height=(source.y+top.height-3)*scale,source.height*scale
        layers[i]=row
    end
    return layers
end
