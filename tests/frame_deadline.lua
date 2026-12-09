local C=dofile("tests/client.lua")
local cpu,price=0,0
function debugprofilestop() return cpu end
-- A second clock with another origin must not be mixed into the deadline.
GetTimePreciseSec=function() return 1000 end
C.weather={type=2}
SkycoatDB={effectSetupComplete=true}
local A=C.load()
local advance=A.advance
local count=0
A.advance=function(s,m,k,n,g,dt,...)
    if s==A.runtime.real and dt>0 then cpu=cpu+price; count=count+1 end
    return advance(s,m,k,n,g,dt,...)
end
local function backlog(inCombat)
    C.combat=inCombat
    C.event(inCombat and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
    count,price=0,.4
    C.clock=C.clock+24
    C.event("WEATHER_CHANGED")
    assert(A.liveWorkPending())
    return count
end
local outside=backlog(false)
assert(outside==4,"free frame should run four 0.4 ms steps against a 1.5 ms deadline, got "..outside)
local function drain()
    price=.04
    for i=1,25 do
        C.advance(1/60)
        if not A.liveWorkPending() then return end
    end
    error("deferred work never completed")
end
drain()
assert(backlog(true)==2,"combat deadline should stop after 0.8 ms")
drain()
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
drain()
local inspect=A.inspectUI
local scans=0
A.inspectUI=function(keys,...)
    assert(keys,"global scans must be interruptible between providers' keys")
    scans=scans+1; cpu=cpu+.85
    return inspect(keys,...)
end
C.event("UI_SCALE_CHANGED")
for i=1,35 do
    local before=scans
    C.advance(1/60)
    assert(scans-before<=2,"a background snapshot overran the deadline")
    if not A.runtime.layoutBatch then break end
end
assert(scans==#A.edgeKeys and not A.runtime.layoutBatch,"partial or duplicated snapshot")
print("Live catch-up shares one measured deadline across callbacks and eventually drains its backlog.")
