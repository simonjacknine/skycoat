local C=dofile("tests/client.lua")
local ids,infos={},{}
for i=1,27 do ids[i]=i; infos[i]={mapID=i,mapType=3,name="Place "..i} end
local reads,clock=0,0
function debugprofilestop() return clock end
GetZoneText=function() return "Place 27" end
C_Map={GetMapInfo=function(id)
    reads=reads+1
    clock=clock+.8
    return infos[id]
end}
local A=C.load()
dofile("tests/fixtures/material_profile_fixture.lua")(A)
A.climateCatalog={maps=ids}
local R=A.runtime
R.nextRead=0
local finished
for i=1,100 do
    local before=reads
    C.advance(1/60)
    assert(reads-before<=2,"one update scanned "..(reads-before).." map records")
    if R.live.thermal==27 then finished=true; break end
end
assert(finished and R.live.place=="Place 27","a partially read catalog never published the final result")
-- A delayed replacement must neither publish an unknown climate nor apply the
-- new climate retroactively to seconds already spent in the previous one.
local polls,oldTime,newTime=0,0,0
A.readZoneClimate=function()
    polls=polls+1
    if polls<=2 then return nil,nil,nil,nil,true end
    return 44,"Hot district","name"
end
local advance=A.advanceWeather
A.advanceWeather=function(s,m,k,n,gain,dt,day,thermal,...)
    if s==R.real and dt>0 then
        if thermal==27 then oldTime=oldTime+dt
        elseif thermal==44 then newTime=newTime+dt end
    end
    return advance(s,m,k,n,gain,dt,day,thermal,...)
end
R.nextRead,R.nextDraw=0,0
C.advance(.05)
assert(R.climatePending and R.live.thermal==27,"partial read erased the displayed climate")
oldTime,newTime=0,0
C.advance(.05)
C.advance(.05)
assert(not R.climatePending and R.live.thermal==44)
assert(math.abs(oldTime-.1)<1e-6 and newTime==0,"delayed climate was applied to the earlier interval")
C.run(.3,20)
assert(newTime>0,"new climate never reached the model")
print("Costly climate reads resume within budget and change the live model at publication.")
