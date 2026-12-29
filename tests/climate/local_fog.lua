-- IsIndoors and IsInInstance are separate signals. The dungeon record must
-- win over the outdoor map, even if the client keeps reporting the zone.
local maps={[1420]="Tirisfal",[1458]="Unterstadt",[1431]="Dämmerwald",[1435]="Sümpfe des Elends",[1429]="Elwynn Forest",[1426]="Dun Morogh"}
local zone,inside,instance,sub=1431,false,nil,""
C_Map={
    GetBestMapForUnit=function() return zone end,
    GetMapInfo=function(id)
        if maps[id] then return {name=maps[id],mapID=id,mapType=3} end
    end,
}
function GetZoneText() return maps[zone] end
GetRealZoneText=GetZoneText
function GetSubZoneText() return sub end
function IsIndoors() return inside end
function IsInInstance() return instance~=nil,instance and "party" or "none" end
function GetInstanceInfo()
    return instance and "Dungeon" or "World",instance and "party" or "none",nil,nil,nil,nil,nil,instance or 0
end
local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local s,l=A.runtime.real,A.runtime.live
local function move(seconds)
    C.event("ZONE_CHANGED_NEW_AREA")
    C.run(seconds or 15)
end
local function fog(n)
    assert(math.abs(s.mist-n)<.001,tostring(s.mist).." vs "..n)
end
local function visible()
    for _,g in ipairs(groups) do
        if g.texture.shown and g.texture.path and g.texture.path:match("^Fog/") then return true end
    end
end
move()
fog(.75)
assert(visible() and s.rain==0 and s.wet==0 and s.wind==0 and s.dust==0)
C.command("climate")
assert(C.messages[#C.messages]:find("Local fog 75%",1,true))
inside=true
move(.5)
assert(s.mist>0 and s.mist<.75,"zone fog did not fade at the door")
C.run(16)
fog(0)
assert(not visible())
inside,zone=false,1420
move()
fog(.50)
inside=true
move()
fog(0)
zone=1458
inside=false
move()
fog(0)
inside,instance=true,2999
move()
fog(.50)
assert(l.climateSource=="instance" and l.kind=="indoors" and visible())
instance=nil
move()
fog(0)
inside,instance,zone,sub=true,189,1420,"Friedhof"
move()
fog(.50)
assert(visible() and l.ambient.humidity==.61)
sub="Bibliothek"
move(.5)
assert(s.mist>0 and s.mist<.50)
C.run(16)
fog(0)
assert(not visible())
inside,instance,sub=false,nil,""
zone=1435
C.weather={type=1,intensity=1}
move()
fog(.28) -- no additive haze on top of existing fog
C.weather={type=3,intensity=1}
move()
fog(.65) -- a real sandstorm can dominate the local fog
C.weather={type=0,intensity=0}
zone=1429
move()
fog(0)
inside,instance=true,109
C.weather={type=2,intensity=1}
move()
fog(.24)
assert(l.kind=="indoors" and s.fall==0 and s.wind==0 and s.snow==0 and visible())
instance=36
move()
fog(0)
instance,zone,sub=nil,1426,"Eisklamm"
move()
fog(0)
assert(l.climateSource=="shelter" and not l.ambient)
C.command("test day clear")
C.command("climate Dämmerwald")
C.command("humidity 0")
C.run(15)
assert(math.abs(A.runtime.sim.mist-.75)<.001 and A.runtime.real.mist==0)
C.command("climate Scharlachrotes Kloster - Friedhof")
C.run(15)
assert(math.abs(A.runtime.sim.mist-.50)<.001)
C.command("climate Scharlachrotes Kloster")
C.run(15)
assert(A.runtime.sim.mist<.001)
print("Local fog, indoor exclusions, instance priority, overlay and climate probe passed.")
