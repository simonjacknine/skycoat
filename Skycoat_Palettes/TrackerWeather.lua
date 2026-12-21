local addonName, palette = ...
local register=SkycoatWeatherProfiles.RegisterProfile
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local data=palette.trackerWeather

local function trackerLayer(spec)
    if spec.class=="rainfilm" then return palette.addRain({},"Ledge")[1] end
    return palette.winterLayer(media.."Tracker\\",spec.id,spec)
end

-- Material and motion use the same contact line. Never register the gust
-- separately: the registry replaces the whole profile for a given layout.
local function rails(name,w,h,x,width,top,bottom,scale)
    local layers={}
    local function strip(spec,contact)
        local row=trackerLayer(spec)
        row.x,row.width=x,width
        row.y,row.height=row.y*scale-contact,row.height*scale
        layers[#layers+1]=row
    end
    for _,spec in ipairs(data.layers) do
        if spec.class=="snowfall" and name~="Tracker" then
            layers[#layers+1]=palette.flurry(name)
        elseif spec.class~="rain" then
            strip(spec,spec.bottom and bottom or top)
        end
        if top~=bottom and (spec.class=="ice" or spec.class=="rainfilm") then
            strip(spec,bottom)
        end
    end
    palette.addWinds(layers,name,true)
    if name=="Tracker" then
        palette.addSand(layers,name)
        palette.addFog(layers,name)
    end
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
for _,spec in ipairs(data.layers) do
    local row=trackerLayer(spec)
    row.x,row.width=4,419
    local scale=math.min(1,2.75/math.max(1,row.height-row.y))
    row.y,row.height=row.y*scale-(top.height-3),row.height*scale
    if spec.class=="snowfall" then
        row=palette.flurry("Sill")
    end
    if spec.class~="rain" then top.layers[#top.layers+1]=row end
    if not row.loop then typing.layers[#typing.layers+1]=row end
end
local gust=palette.addSillGust(top.layers)
palette.addSand(top.layers,"Sill")
palette.addSand(typing.layers,"Sill",true)
palette.addRain(top.layers,"Sill")
gust.y=gust.height+2-top.height
for id=1,10 do
    local key=id==1 and "chat" or "chat"..id
    for _,layout in ipairs(palette.chatWinter.layouts) do
        register(key,layout.."-Top",top)
        register(key,layout.."-Typing-Top",typing)
    end
end

-- QuestTargets exposes only the verified metal edge below the quest text.
local window=rails("NextWindow",256,100,0,256,94,94,.55)
register("next","QuestTargets-Window-Metal-Bottom",window)

-- The bare compasses have gaps. Keep their deposits on the circular faces,
-- and reserve the continuous strips for an actual backing plate.
local face={width=60,height=60,layers={}}
palette.addWinds(face.layers,"Compass")
face.layers[#face.layers+1]=palette.flurry("Compass")
for _,id in ipairs({"R03","I01","I03","S02","R04"}) do
    local row=palette.winterLayer(media.."Minimap\\StandardRing\\",id,palette.minimapWinter.layers[id])
    local s=60/242
    row.x,row.y=(row.x-5.5)*s,(row.y+5.5)*s
    row.width,row.height=row.width*s,row.height*s
    face.layers[#face.layers+1]=row
end
palette.addRain(face.layers,"Compass")
register("nextbar","QuestTargets-Compass",face)
local horizontal=rails("NextH",270,60,24,222,1,59,.86)
local vertical={width=60,height=270,layers={}}
for _,spec in ipairs(palette.chatWinter.layers) do
    local row=palette.winterLayer(media.."Chat\\",spec.id,spec)
    row.x,row.y,row.height=-4,-26,218
    if spec.class~="rain" then
        vertical.layers[#vertical.layers+1]=spec.class=="snowfall" and palette.flurry("NextV") or row
    end
end
palette.addWinds(vertical.layers,"NextV",true)
palette.addRain(vertical.layers,"NextV")
horizontal.compass,vertical.compass=face,face
register("nextbar","QuestTargets-Wind-H",horizontal)
register("nextbar","QuestTargets-Wind-V",vertical)
