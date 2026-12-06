-- Explicit simulated client signals. Profiles, condensation, grains, pools,
-- wind and texture regions come from the normal addon's live driver.
local maps = {
    [1434] = {mapID=1434,name="Schlingendorntal",mapType=3,parentMapID=1415},
    [1449] = {mapID=1449,name="Krater von Un'Goro",mapType=3,parentMapID=1414},
    [1446] = {mapID=1446,name="Tanaris",mapType=3,parentMapID=1414},
    [1415] = {mapID=1415,name="Östliche Königreiche",mapType=2,parentMapID=947},
    [1414] = {mapID=1414,name="Kalimdor",mapType=2,parentMapID=947},
    [947] = {mapID=947,name="Azeroth",mapType=1,parentMapID=0},
}
local current = 1434
C_Map = {
    GetBestMapForUnit=function(unit) assert(unit=="player"); return current end,
    GetMapInfo=function(id) return maps[id] end,
}
function GetRealZoneText() return maps[current].name end
GetZoneText=GetRealZoneText
function GetSubZoneText() return "" end
function IsInInstance() return false,"none" end
function GetInstanceInfo()
    return current==1434 and "Östliche Königreiche" or "Kalimdor","none",0,"",0,0,false,current==1434 and 0 or 1
end

local P=dofile("dev/preview_scene.lua")
local C,R=P.C,P.A.runtime
local world=R.real
Enum.UIMapType={Cosmic=0,World=1,Continent=2,Zone=3,Dungeon=4,Micro=5,Orphan=6}
C.hour,C.minute,C.day=12,0,true
C.event("PLAYER_ENTERING_WORLD")
P.layout(0,"contour")
C.command("effekt stark")

local function weather(kind,intensity)
    C.weather={type=kind,intensity=intensity}
    C.event("WEATHER_CHANGED")
end

function P.prepare(preroll)
    -- Take the three known references at the same mock instant. No elapsed
    -- sandstorm time or deposited material enters the filmed initial state.
    for level,word in ipairs({"leicht","mittel","stark"}) do
        weather(Enum.WeatherType.Sandstorm,level*20)
        C.command("messen "..word)
    end
    weather(Enum.WeatherType.Clear,0)
    assert(world.rain==0 and world.blow==0 and world.wet==0)
    if preroll>0 then C.run(preroll,25) end
end

function P.travel(id)
    current=id
    C.event("ZONE_CHANGED_NEW_AREA")
    assert(R.real==world and R.live.place==maps[id].name)
end

function P.storm(level)
    if level then weather(Enum.WeatherType.Sandstorm,level*20)
    else weather(Enum.WeatherType.Clear,0) end
    assert(R.live.kind==(level and "sand" or "clear") and R.live.level==level)
end

local function outlet(corner,id)
    local edge=R.edges.actionbar
    local group=edge.pool.overflow
    local sprite=group and group[id]
    if not (corner and corner.drop>0 and corner.dropP<1 and not corner.solidDrop
        and sprite and sprite.shown and sprite.t.shown and sprite.alpha>.05 and sprite.asset=="OverDrop") then return end
    local a=edge.geom.anchor
    local _,ay=a:GetCenter()
    return P.height-(ay+sprite.y)*a:GetEffectiveScale()
end

function P.readout()
    local l,s=R.live,R.real
    assert(R.mode=="live" and s==world and l.place==maps[current].name and l.minute==720 and l.day)
    local profile=P.A.climateCatalog.ambientByMap[current]
    assert(profile and l.ambient==profile,"The readout must use the live model profile for this map")
    assert(l.kind=="clear" or l.kind=="sand")
    -- No rainfall, snowfall, melt residue or dawn dew can supply these drops.
    assert(s.rain==0 and s.fall==0 and s.snow==0 and s.ice==0 and s.dew==0)
    local pair=s.runoff and s.runoff.actionbar
    local left,right=pair and pair[1],pair and pair[2]
    return {map=current,place=l.place,air=l.thermal,humidity=profile.humidity,looseSand=profile.sand,
        kind=l.kind,level=l.level or 0,
        weather=P.A.weatherNames[l.kind],effect=P.A.levelNames[SkycoatDB.effekt],
        condensation=s.condensation or 0,impact=s.sandImpact or 0,
        left=left and left.drift or 0,right=right and right.drift or 0,
        wind=s.windX or 0,bearing=s.windBearing or 0,
        leftDrop=outlet(left,1),rightDrop=outlet(right,2)}
end

return P
