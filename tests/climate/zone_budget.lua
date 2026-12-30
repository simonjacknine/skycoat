-- Simulate one 0.8 ms map or area read per combat frame, including
-- partial rows, warm-cache hierarchy walks and a portal during a walk.
local A={}
for _,file in ipairs({"Core/Live","Climate/ClimateCatalog","Climate/ZoneClimate"}) do
    assert(loadfile("Skycoat/"..file..".lua"))("Skycoat",A)
end
local now,reads,misses=0,0,0
local map,zone=7002,"Ironforge"
local links={[7002]=7001,[7001]=1426}
local function budget() return reads<1 end
function GetTime() return now end
function GetZoneText() return zone end
GetRealZoneText=GetZoneText
C_Map={
    GetBestMapForUnit=function() return map end,
    GetMapInfo=function(id)
        reads=reads+1
        if id==1455 then misses=misses+1; return nil end
        local name=id==1426 and "Dun Morogh" or "Floor "..id
        return {mapID=id,mapType=links[id] and 5 or 3,name=name,parentMapID=links[id]}
    end,
    GetAreaInfo=function(id)
        reads=reads+1
        return id==1537 and "Ironforge" or "Area "..id
    end,
}
A.climateCatalog={maps={[1455]=42,[1426]=-12},areaByMap={[1455]=1537,[1426]=1}}
local function frame()
    reads=0
    local t,name,source,_,pending=A.readZoneClimate(budget)
    assert(reads<=1,"multiple metadata calls in one frame")
    now=now+.25
    return pending,t,name,source
end
local function finish(maxFrames,expected)
    for i=1,maxFrames do
        local pending,t,name,source=frame()
        if not pending then
            assert(t==expected,tostring(t).." instead of "..tostring(expected))
            return i,name,source
        end
    end
    error("lookup did not finish")
end
local _,name,source=finish(12,-12)
assert(name=="Dun Morogh" and source=="parent" and misses==1)
-- A repeated event should refresh the active hierarchy without restarting
-- the failed translation immediately, even when the initial scan was slow.
A.invalidateZoneClimate()
assert(frame() and misses==1)
-- A different lookup can supersede an unfinished parent chain.
map=1455
finish(10,42)
map=7002
assert(frame())
links[7001]=1455
A.invalidateZoneClimate()
finish(10,42)
-- No repeated map or area calls on stable hits after localization succeeds.
C_Map.GetMapInfo=function(id)
    reads=reads+1
    return {mapID=id,mapType=3,name="New "..id,parentMapID=links[id]}
end
finish(10,42)
for i=1,10 do assert(not frame() and reads==0) end
-- Explicit invalidation also discards work when the current ID is unchanged.
map=7001
assert(frame())
links[7001]=1426
A.invalidateZoneClimate()
assert(finish(2,-12)==2)
-- The deepest legal chain must resume even if it takes multiple seconds.
for i=1,11 do links[8000+i]=i==1 and 1426 or 7999+i end
map=8011
assert(finish(12,-12)==12)
links[8001]=8011
A.invalidateZoneClimate()
assert(finish(12,42)==11,"the cycle must stop before revisiting its first ID")
-- Incomplete metadata in an earlier frame must still cause a fresh walk.
local streamed=false
local getMap=C_Map.GetMapInfo
C_Map.GetMapInfo=function(id)
    local info=getMap(id)
    if id==7001 and not streamed then info.name=nil end
    return info
end
map=7001
finish(10,-12)
streamed=true
links[7001]=1455
now=now+2
assert(finish(2,42)==2)
-- An active battleground with no physical ID may need both metadata APIs.
function IsInInstance() return true,"pvp" end
A.climateCatalog={maps={[1459]=-14},areaByMap={[1459]=2597},battlegroundMaps={[1459]=30}}
map=1459
C_Map.GetMapInfo=function() reads=reads+1 end
C_Map.GetAreaInfo=function(id) reads=reads+1; assert(id==2597); return "Alterac Valley" end
local frames,place,how=finish(2,-14)
assert(frames==2 and place=="Alterac Valley" and how=="map")
print("Map hierarchy and localization share the metadata budget without losing progress.")
