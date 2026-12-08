local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local A=C.load()
local scans,builds=0,0
local inspect,resolve=A.inspectUI,A.resolveEdges
A.inspectUI=function(...) scans=scans+1; return inspect(...) end
A.resolveEdges=function(...) builds=builds+1; return resolve(...) end

for i=1,10 do C.event("PLAYER_TARGET_CHANGED") end
assert(scans==0 and builds==0 and not A.runtime.edges.target.active)
C.advance(1/60)
assert(scans==1 and A.runtime.edges.target.active)
assert(builds<18,"distant visible neighbours must keep their geometry")

scans,builds=0,0
for i=1,10 do C.event("UI_SCALE_CHANGED") end
assert(builds==0 and scans==0)
C.advance(1/60)
assert(scans==#A.edgeKeys and builds<=2 and A.runtime.layoutBatch)
local ticks=1
while A.runtime.layoutBatch do
    builds=0
    C.advance(1/60)
    assert(builds<=2,"global invalidation exceeded per-frame build budget")
    ticks=ticks+1
    assert(ticks<=18)
end
assert(scans==#A.edgeKeys and A.runtime.edges.player.active)

local timers={}
C_Timer={NewTimer=function(delay,callback)
    assert(delay>0)
    local handle={callback=callback,Cancel=function(self) self.cancelled=true end}
    timers[#timers+1]=handle
    return handle
end}
C.command("live")
C.run(1,60)
local sleeping=assert(timers[#timers])
C.command("off")
assert(sleeping.cancelled)
sleeping.callback()
local n=scans
C.run(.75,60)
assert(scans==n,"an obsolete timer woke the disabled driver")
C.command("on")
C.run(.5,60)
C.event("PLAYER_LEAVING_WORLD")
local last=timers[#timers]
assert(last.cancelled)
last.callback()
C.event("PLAYER_ENTERING_WORLD")
assert(A.runtime.edges.player.active)
print("Target event coalescing, bounded scale rebuild and stale timer cancellation passed.")
