local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local function scene()
    local s=A.newState(1729)
    A.restoreRunoff(s,{})
    local c=s.runoff.tracker[2]
    c.bank,c.pool,c.glaze,c.poolSediment=.073,.31,.16,.09
    c.packets[1]={snow=.018,water=.065,ice=.012,p=.19,shape=19,serial=1}
    c.serial=1
    s.cold,s.runoffActive=.23,1
    return s
end

local function same(a,b)
    if type(a)~="table" then assert(a==b); return end
    for k,v in pairs(a) do same(v,b[k]) end
    for k in pairs(b) do assert(a[k]~=nil) end
end

local model=scene()
local n
A.countBenchmark=function(key,value)
    if key=="Runoff corner steps" then n=value end
end
local function step(s)
    A.advanceRunoff(s,.8,.42)
end
step(model)
assert(n==3,"one loaded corner needs three substeps")
local reference=scene()
for i=1,3 do A.advanceRunoff(reference,.8/3,.42) end
same(A.saveRunoff(model),A.saveRunoff(reference))

-- Replacement geometry changes future travel time only. Disabling and
-- restoring it between ticks retains every reservoir and in-flight packet.
local original=A.runoffTimes.tracker
A.recordRunoffTimes("tracker",{})
A.wakeRunoff(model,"tracker")
A.recordRunoffTimes("tracker",original or {})
step(model)
step(reference)
same(A.saveRunoff(model),A.saveRunoff(reference))
assert(model.runoffActive==reference.runoffActive)

local empty=A.newState(1729)
A.restoreRunoff(empty,{})
empty.cold=.8
step(empty)
assert(n==0,"cold dry air alone cannot feed an empty route")
empty.rain=.09
step(empty)
assert(n>3 and empty.runoff.tracker[1].feed>0)
assert(model.runoff.tracker[1].feed==0,"weather in one state cannot wake another state")
print("Runoff route selection, substeps, adapter rebinding and independent weather states passed.")
