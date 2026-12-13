local addonName, palette = ...
local register=SkycoatWeatherProfiles.RegisterProfile
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local data=palette.trackerWeather

-- Material and motion use the same contact line. Never register the gust
-- separately: the registry replaces the whole profile for a given layout.
local function rails(name,w,h,x,width,top,bottom,scale)
    local layers={}
    local function strip(spec,contact)
        local row=palette.winterLayer(media.."Tracker\\",spec.id,spec)
        row.x,row.width=x,width
        row.y,row.height=row.y*scale-contact,row.height*scale
        layers[#layers+1]=row
    end
    for _,spec in ipairs(data.layers) do
        if spec.class=="snowfall" and name~="Tracker" then
            layers[#layers+1]=palette.flurry(name)
        else
            strip(spec,spec.bottom and bottom or top)
        end
        if top~=bottom and (spec.class=="ice" or spec.class=="rainfilm") then
            strip(spec,bottom)
        end
    end
    palette.addWinds(layers,name,true)
    return {width=w,height=h,layers=layers}
end

local header="UI-QuestTracker-Primary-Objective-Header"
local canvas=data.layers[1]
local tracker=rails("Tracker",data.width,data.height,canvas.x,canvas.width,data.top,data.bottom,1)
register("tracker",header,tracker)
register("tracker",header.."-C60",tracker)

-- The metal lower lip of ChatFrame1 has nine usable units below the
-- messages. Fit the same narrow ledges as the objective header here.
local sill={width=439,height=16,layers={},chatExterior=true,chatSill=true,detached=true}
for _,spec in ipairs(data.layers) do
    local row=palette.winterLayer(media.."Tracker\\",spec.id,spec)
    row.x,row.width=4,419
    local contact=spec.bottom and 11.6 or 11.5
    local scale=math.min(.95,5.25/math.max(1,row.y),4.15/math.max(1,row.height-row.y))
    row.y,row.height=row.y*scale-contact,row.height*scale
    sill.layers[#sill.layers+1]=spec.class=="snowfall" and palette.flurry("Sill") or row
end
palette.addSillGust(sill.layers)
for id=1,10 do
    for _,layout in ipairs(palette.chatWinter.layouts) do
        register(id==1 and "chat" or "chat"..id,layout.."-Sill",sill)
    end
end

-- QuestTargets exposes only the verified metal edge below the quest text.
register("next","QuestTargets-Window-Metal-Bottom",rails("NextWindow",256,100,0,256,94,94,.55))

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
register("nextbar","QuestTargets-Compass",face)
local horizontal=rails("NextH",270,60,24,222,1,59,.86)
local vertical={width=60,height=270,layers={}}
for _,spec in ipairs(palette.chatWinter.layers) do
    local row=palette.winterLayer(media.."Chat\\",spec.id,spec)
    row.x,row.y,row.height=-4,-26,218
    vertical.layers[#vertical.layers+1]=spec.class=="snowfall" and palette.flurry("NextV") or row
end
palette.addWinds(vertical.layers,"NextV",true)
horizontal.compass,vertical.compass=face,face
register("nextbar","QuestTargets-Wind-H",horizontal)
register("nextbar","QuestTargets-Wind-V",vertical)
