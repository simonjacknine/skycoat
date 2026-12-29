local addonName, palette = ...
local register=palette.RegisterProfile
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local data=palette.trackerWeather

local function trackerLayer(spec)
    return palette.winterLayer(media.."Tracker\\",spec.id,spec)
end

-- Material and motion use the same contact line. Never register the gust
-- separately: the registry replaces the whole profile for a given layout.
local function trackerRails()
    local canvas=data.layers[1]
    local layers,gustIndex={}
    local function strip(row,contact)
        row.x,row.width=canvas.x,canvas.width
        row.y=row.y-contact
        layers[#layers+1]=row
    end
    -- Each ledge has its own local film, including the lower tracker rail.
    strip(palette.addRain({},"Ledge")[1],data.top)
    strip(palette.addRain({},"LowerLedge")[1],data.bottom)
    for _,spec in ipairs(data.layers) do
        if spec.class=="meltwater" then gustIndex=#layers+1 end
        strip(trackerLayer(spec),spec.bottom and data.bottom or data.top)
        if spec.class=="ice" then strip(trackerLayer(spec),data.bottom) end
    end
    palette.addWinds(layers,"Tracker",true,gustIndex)
    palette.addSand(layers,"Tracker")
    palette.addFog(layers,"Tracker")
    palette.addFog(layers,"TrackerLower")
    palette.addRain(layers,"Tracker")
    return {width=data.width,height=data.height,layers=layers}
end

local header="UI-QuestTracker-Primary-Objective-Header"
local tracker=trackerRails()
palette.unitShapes.rails=tracker
-- A portrait covers the inner end of a unit bar. Use the short vertical
-- grain lane for the exposed end, leaving both tracker outlets intact.
local flank=palette.sandLayers("ShortFlank")
palette.configureRows(flank)
palette.unitShapes.sandFlank=flank[1]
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
sill(palette.addRain({},"ChatLedge")[1])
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

-- BBF Big Healthbar has a floating name just above the metal. Its banks
-- taper under the text while keeping the full relief on both shoulders.
local function ledge(prefix)
    local path=media.."BBFLedge\\"..prefix
    local sand={class="sand",point="TOPLEFT",relativePoint="TOPLEFT",
        x=0,y=12,width=130,height=16,phases={},thaw={}}
    for i=1,8 do
        sand.phases[i]=path.."D02P"..i..".tga"
        sand.thaw[i]=path.."D03P"..i..".tga"
    end
    local snow=palette.winterLayer(path,"S02",{class="snow",x=0,y=12,width=130,height=16,stages=9})
    palette.configureRows({snow,sand})
    return {snow=snow,sand=sand}
end
palette.unitShapes.ledge=ledge("")
palette.unitShapes.guardedLedge=ledge("Badge")
