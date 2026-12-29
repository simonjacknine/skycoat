local zones={[1426]="Dun Morogh",[1432]="Loch Modan",[1455]="Eisenschmiede",
    [1416]="Alteracgebirge",[1452]="Winterquell",[1430]="Gebirgspass der Totenwinde"}
local map,sub,mini,area,indoors=1426,"Eisklammtal",nil,nil,false
local areaReads=0
C_Map={
    GetBestMapForUnit=function() return map end,
    GetMapInfo=function(id)
        if id==9000 then return {mapID=id,mapType=5,name="Eisklamm",parentMapID=1426} end
        if zones[id] then return {mapID=id,mapType=3,name=zones[id]} end
    end,
    GetAreaInfo=function(id)
        if id==800 then areaReads=areaReads+1; return "Col localisé" end
    end,
}
function GetZoneText() return zones[map] end
GetRealZoneText=GetZoneText
function GetSubZoneText() return sub end
function GetMinimapZoneText() return mini end
function GetAreaText() return area end
function IsIndoors() return indoors end

local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(1729)
C.command("fractures off") -- Isolate melting from the normal release of a mature tip.
local live,s=A.runtime.live,A.runtime.real
local function weather(id,seconds)
    C.weather={type=id,intensity=.9}
    C.event("WEATHER_CHANGED")
    C.run(seconds)
end
local function visit(id,name,temperature,event)
    map,sub=id,name
    C.event(event or "ZONE_CHANGED")
    assert(live.thermal==temperature,("%s in %d expected %d C, got %s"):format(
        tostring(name),id,temperature,tostring(live.thermal)))
    assert(live.kind=="indoors" and not live.ambient and not live.level)
end

-- Grow real deposits in Dun Morogh, including a glaze from freezing rain.
weather(1,35)
weather(2,75)
local snow,ice,frost,seed=s.snow,s.ice,s.frost,s.coverSeed
assert(snow>.1 and ice>.1 and frost>.1 and seed and s.icicle==1 and s.melt==0)
indoors=true
visit(1426,"Eisklamm",-12,"ZONE_CHANGED_INDOORS")
assert(live.place==sub and live.clientKind=="snow")
C.command("climate")
assert(C.messages[#C.messages]:find("Eisklamm · -12 °C · Frozen shelter",1,true))
C.run(120)
assert(s.snow==snow and s.coverSeed==seed and s.ice>=ice and s.frost>=frost and s.icicle==1)
assert(s.melt==0 and s.thawFilm==0 and s.surfaceC<0 and s.fall==0 and s.wind==0 and not s.iceWindWait)
weather(1,30)
assert(s.rain==0 and s.snow==snow and s.ice>=ice and s.melt==0)

-- A subzone change alone can take us from a cave to a heated building.
visit(1426,"Brauerei Donnerbräu",20)
C.run(12)
assert(s.snow>0 and s.snow<snow and s.ice<ice and s.icicle<1 and s.melt>0)
visit(1426,"Coldridge Pass",-12)
local remaining,glaze,tip=s.snow,s.ice,s.icicle
local freeze,warmth=A.profileWeatherPhase(s)
assert(s.surfaceC>0 and freeze==0 and warmth==0,"warm frame still signals thaw after entering the pass")
C.run(1)
assert(s.snow==remaining and s.ice==glaze and s.icicle==tip and s.surfaceC>0)
C.run(30)
assert(s.snow==remaining and s.ice>=glaze and s.melt==0,"remaining deposits thawed in the pass")

for _,name in ipairs({"Nordtorpass","South Gate Pass","Höhle der Frostmähnen","The Grizzled Den",
    "Gebirgspass von Dun Morogh","Col localisé"}) do
    visit(1426,name,-12)
end
local calls=areaReads
C.run(12)
assert(calls>0 and areaReads==calls,"repeated localized area lookup")
mini="Südtorpass"
visit(1426,"",-12)
visit(1426,"Kharanos",20)
-- Zone APIs can stream separately. A parent name is not a local site.
local zoneText=GetZoneText
mini="Eisklamm"
GetRealZoneText=nil
visit(1426,"Dun Morogh",-12)
visit(1426,"Brauerei Donnerbräu",20)
GetRealZoneText,GetZoneText=zoneText,nil
visit(1426,"Dun Morogh",-12)
GetZoneText=zoneText
mini,area="Dun Morogh","Frostmane Hold"
visit(1426,"",-12)
area="Dun Morogh"
visit(9000,"",-12)
mini,area=nil,nil
visit(1416,"Eisfellhöhle",-4)
visit(1452,"Mazthoril",-18)
visit(1452,"Frostfire Hot Springs",20)
visit(1452,"Eisklamm",20)
visit(1432,"Nordtorpass",20)
visit(1430,"Gebirgspass der Totenwinde",20)
visit(1426,"",20)
visit(1426,"Eisenschmiede",42)
visit(1455,"Eisklamm",42)
C.run(120)
assert(s.snow==0 and s.ice==0 and s.frost==0 and s.icicle==0)

-- A battleground can expose only the physical map and subzone. An unrelated
-- raid must ignore the same label, even when its own zone climate is cold.
local physical=30
function GetInstanceInfo() return "Instance",physical==30 and "pvp" or "raid",nil,nil,nil,nil,nil,physical end
visit(1455,"Icewing Cavern",-14)
visit(1455,"Icewing Bunker",20)
physical=533
visit(1459,"Icewing Cavern",20)
GetInstanceInfo=nil

-- A missing signal is recovered by the regular poll, including a change
-- between two indoor locations without a map change.
visit(1426,"Kharanos",20)
sub="Eisklamm"
C.run(5)
assert(live.thermal==-12 and live.kind=="indoors")
indoors=false
C.run(5)
assert(live.kind=="rain" and live.thermal==-12 and live.ambient==A.climateCatalog.ambientByMap[1426])
assert(live.place=="Dun Morogh" and not s.coldShelter)
print("Frozen caves and passes retain deposits under cover. Heated interiors still thaw them.")
