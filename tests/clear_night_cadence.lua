local C=dofile("tests/client.lua")
C.hour,C.minute,C.day=0,0,false
C.weather={type=0,intensity=0}
SkycoatDB={effectSetupComplete=true,seed=1729,effekt=3,wischen=false}
local A=C.load()
local tracker=A.runtime.edges.tracker
C.run(2,120)
local star
for _,row in pairs(tracker.pool.stars or {}) do if row.shown then star=row; break end end
assert(star,"a clear night needs a visible tracker star")
local runoffCalls,changes=0,0
local draw=A.drawRunoff
function A.drawRunoff(...)
    runoffCalls=runoffCalls+1
    return draw(...)
end
for i=1,120 do
    local old=star.alpha
    C.advance(1/120)
    if old~=star.alpha then changes=changes+1 end
end
assert(changes>=3 and changes<=5,"expected gently changing starlight")
assert(runoffCalls==0,"a starlight deadline woke the dry material renderer")
C.weather={type=2,intensity=.9}
C.event("WEATHER_CHANGED")
C.run(.7,120)
assert(A.runtime.real.fall>0 and runoffCalls>0,"new weather did not wake the material renderer")
print("A clear night animates starlight alone and wakes material when snow arrives.")
