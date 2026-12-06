local C=dofile("tests/client.lua")
local zones={
    [1426]={name="Dun Morogh",mapID=1426,mapType=3,parentMapID=1415},
    [1455]={name="Eisenschmiede",mapID=1455,mapType=3,parentMapID=1415},
    [1452]={name="Winterquell",mapID=1452,mapType=3,parentMapID=1414},
}
local current=1426
Enum.UIMapType={Cosmic=0,World=1,Continent=2,Zone=3,Dungeon=4,Micro=5,Orphan=6}
C_Map={
    GetBestMapForUnit=function(unit) assert(unit=="player"); return current end,
    GetMapInfo=function(id) return zones[id] end,
}
function GetRealZoneText() return zones[current] and zones[current].name or "" end
GetZoneText=GetRealZoneText
function GetSubZoneText() return "" end
function GetInstanceInfo() return "Östliche Königreiche","none",0,"",0,0,false,0 end
function IsInInstance() return false,"none" end
C.hour=12; C.day=true
local A=C.load()
local live,material=A.runtime.live,A.runtime.real
assert(type(live.thermal)=="number" and live.thermal<0,
    "Login in Dun Morogh must supply sub-zero air in clear daylight")
C.run(32)
assert(material.frost>.05 and material.snow==0 and material.fall==0,"dry cold must make rime without snowfall")
C.hour=0; C.day=false; C.event("DIEL_CYCLE_CHANGED")
assert(live.thermal<0,"Dun Morogh must stay frozen at night")
C.weather={type=1,intensity=61}; C.event("WEATHER_CHANGED"); C.run(28)
assert(live.kind=="rain" and live.level==1 and material.ice>.09,"confirmed cold rain must glaze the existing material")
local ice,shape=material.ice,material.sites.wet[1].shape
current=1455; C.weather={type=0}; C.event("ZONE_CHANGED_INDOORS")
assert(live.thermal>=35 and live.kind=="clear" and live.level==nil,"hot Ironforge must win on entry")
assert(A.runtime.real==material and material.ice==ice and material.sites.wet[1].shape==shape,
    "crossing the threshold must preserve the deposit")
C.run(24)
assert(material.ice<ice*.3 and material.cold<.5,"forge heat must thaw the same glaze at midnight")
local function said(word,from)
    for i=from,#C.messages do if C.messages[i]:find(word,1,true) then return true end end
end
local first=#C.messages+1
C.command("klima")
assert(A.runtime.mode=="live" and said("Eisenschmiede",first) and said("°C",first) and said("Fassung",first),
    "readout must identify the live place, the air target and the temperature reached by the metal")
first=#C.messages+1
C.command("status")
assert(said("Eisenschmiede",first) and said("°C",first),"status must identify the source of the modeled temperature")
C.command("klima Dun Morogh")
local manual=A.runtime.sim
assert(A.runtime.mode=="test" and A.runtime.manual.thermal<0 and A.runtime.manual.kind=="clear")
assert(manual~=material and manual.sites.wet[1].shape==material.sites.wet[1].shape and manual.wet==material.wet,
    "testing a climate must begin with a copy of the shown deposits")
C.command("wetter regen"); C.run(14)
assert(manual.ice>0 and A.runtime.manual.thermal<0)
C.command("klima Ironforge")
assert(manual==A.runtime.sim and A.runtime.manual.thermal>=35 and A.runtime.manual.kind=="rain",
    "a named probe must change the temperature independently of the weather and keep the material")
C.command("klima OrtOhneProfil")
assert(manual==A.runtime.sim and A.runtime.manual.thermal>=35,"an unrecognized name must leave the ongoing probe intact")
current=1452; C.hour=12; C.day=true; C.weather={type=781}
C.command("live"); C.run(24)
assert(A.runtime.mode=="live" and live.thermal<0 and material.frost>0 and live.kind=="unknown" and not live.level,
    "returning live in Winterspring must cool even with unavailable weather, without manufacturing snow")
current=nil; C.event("PLAYER_ENTERING_WORLD")
assert(live.thermal==nil and live.kind=="unknown","a loading screen must release the previous zone input")
current=1455; C.run(5)
assert(live.thermal>=35,"the periodic read must recover after the map becomes available")
C.run(24)
local hot=assert(material.surfaceC)
current=nil; C.event("ZONE_CHANGED_NEW_AREA"); C.run(1)
assert(live.thermal==nil and material.surfaceC and material.surfaceC>hot*.5,
    "a gap in the reported location must not erase the metal's heat")
current=1452; C.event("ZONE_CHANGED_NEW_AREA"); C.run(.1)
assert(live.thermal<0 and material.surfaceC>0 and material.surfaceC<hot,
    "after a loading gap the next zone must act on the surviving heat")
print("Zonenklima beim Login, Reif und Eisregen, Schmiedehitze bei Nacht, Status, Einzeltests und Kartenwechsel geprüft.")
