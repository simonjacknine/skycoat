local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
dofile("tests/action_fixture.lua")(C)
local zone=1446
local zones={[1446]="Tanaris",[1451]="Silithus",[1429]="Elwynn Forest"}
C_Map={
    GetBestMapForUnit=function(unit) assert(unit=="player"); return zone end,
    GetMapInfo=function(id) if zones[id] then return {mapID=id,name=zones[id],mapType=3} end end,
}
function GetRealZoneText() return zones[zone] end
GetZoneText=GetRealZoneText
C.day=true
local A=C.load()
local R=A.runtime
C.command("seed 1701")
C.command("sandsturm")
assert(R.mode=="sandsturm" and A.period.sandsturm==64,"the standalone 64-second sandstorm study must be selectable")
local samples={{0,"clear"},{5.999,"clear"},{6,"sand",1},{17.999,"sand",1},{18,"sand",2},
    {29.999,"sand",2},{30,"sand",3},{51.999,"sand",3},{52,"clear"},{63.999,"clear"}}
for _,row in ipairs(samples) do
    for _,time in ipairs({row[1],row[1]+64}) do
        local minute,kind,level,gain,day,temp,place,ground=A.sandScene(time)
        assert(minute==720 and day and gain==1 and kind==row[2] and level==row[3])
        assert(place=="Tanaris" and temp==A.climateCatalog.maps[1446] and ground==A.climateCatalog.ambientByMap[1446])
    end
end
local study=R.sim
C.run(31,8)
assert(R.sim==study and study.kind=="sand" and study.blow>.57)
C.command("effekt leicht")
assert(R.sim==study and SkycoatDB.effekt==1)
C.run(26,8)
assert(R.sim==study and study.kind=="clear" and study.blow<.01 and study.drift>.2)
C.run(8,8)
assert(R.sim==study and study.kind=="clear","wrapping the timeline must carry the same deposits forward")
local read=C.reads
C.command("live")
assert(R.mode=="live" and C.reads>read and R.live.kind=="clear")
-- Finish the preceding live interval before testing instantaneous zone reads.
for i=1,100 do
    if not A.liveWorkPending() then break end
    C.advance(1/60)
end
assert(not A.liveWorkPending() and R.real.kind=="clear")

-- A report from any zone, even while the world map is unlocated, drives
-- the same storm. An arid climate by itself can only deposit ambient sand.
local world=R.real
for id,temperature in pairs(A.climateCatalog.maps) do
    zone=id
    for _,weather in ipairs({{type=3},{type=0}}) do
        C.weather=weather
        local before=C.reads
        C.event("ZONE_CHANGED_NEW_AREA")
        local expected=weather.type==3 and "sand" or "clear"
        assert(C.reads>before and R.live.kind==expected and R.real.kind==expected and R.live.thermal==temperature)
    end
end
for _,id in ipairs({1446,1451,1429,999999}) do
    zone=id
    C.weather={type=3}
    C.event("ZONE_CHANGED_NEW_AREA")
    C.run(2,8)
    assert(R.real==world and R.live.kind=="sand" and R.live.level==1 and world.blow>.19)
    C.weather={type=4,intensity=1}; C.event("WEATHER_CHANGED"); C.run(8,8)
    assert(world.kind=="misc" and world.blow==0 and world.sandImpact==0)
end
zone=1446
for _,report in ipairs({{type=0,intensity=1},{type=889,intensity=1},{}}) do
    C.weather=report; C.event("WEATHER_CHANGED"); C.run(2,8)
    assert(world.blow==0 and world.sandImpact==0 and R.live.level==nil)
end
C.command("test tag sandsturm stark")
assert(R.mode=="test" and R.manual.kind=="sand" and R.manual.level==3,"existing individual tests stay independent")
print("64-Sekunden-Sandsturm, getrennte Darstellung, alle Wetterstufen und ortsunabhängige Live-Meldungen geprüft.")
