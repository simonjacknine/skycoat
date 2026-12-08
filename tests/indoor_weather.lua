local C=dofile("tests/client.lua")
local indoors=false
local reads=0
function IsIndoors() reads=reads+1; return indoors end
C.hour,C.minute=6,30
local A=C.load()
local outside=-12
local profile={humidity=.95,sand=1}
A.readZoneClimate=function() return outside,"Test zone","map",profile end
local live,state=A.runtime.live,A.runtime.real

for _,case in ipairs({{2,"snow","snow"},{1,"rain","wet"},{3,"sand","dust"}}) do
    local id,kind,field=unpack(case)
    outside=kind=="snow" and -12 or 23
    indoors=false
    C.weather={type=id,intensity=.9}
    C.event("ZONE_CHANGED_NEW_AREA")
    C.run(35,20)
    C.event("WEATHER_CHANGED")
    local deposit=state[field]
    assert(deposit>.02,kind)
    indoors=true
    C.event("ZONE_CHANGED_INDOORS")
    assert(live.kind=="indoors" and live.clientKind==kind and not live.ambient and live.thermal>=20)
    assert(state[field]==deposit and state==A.runtime.real)
    C.run(2,20)
    assert(state[field]>0,kind.." vanished at the threshold")
    C.run(60,20)
    assert(state[field]<deposit and state.dew==0 and state.blow==0 and state.rain==0 and state.fall==0,kind)
    assert(not state.groundSand and not state.condenseRate)
    indoors=false
    C.event("ZONE_CHANGED_INDOORS")
    assert(live.kind==kind and live.thermal==outside and live.ambient==profile)
end

-- Some boundaries have no subzone event. Use the existing weather read cadence.
local before=reads
indoors=true
outside=42
C.run(5,60)
assert(live.kind=="indoors" and live.thermal==42 and reads-before<=2)
IsIndoors=function() error("unavailable") end
C.event("WEATHER_CHANGED")
assert(live.kind=="indoors")
C.command("test night snow heavy")
C.run(4,20)
assert(A.runtime.sim.kind=="snow" and A.runtime.sim.fall>0)
print("Indoor transitions preserve deposits, suppress outdoor weather and recover on exit.")
