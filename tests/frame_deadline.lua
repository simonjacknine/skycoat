local C=dofile("tests/client.lua")
local cpu,price=0,0
function debugprofilestop() return cpu end
-- A second clock with another origin must not be mixed into the deadline.
GetTimePreciseSec=function() return 1000 end
C.weather={type=2}
SkycoatDB={effectSetupComplete=true}
local A=C.load()
dofile("tests/material_profile_fixture.lua")(A)
C.advance(0)
local advance=A.advanceWeather
local count=0
A.advanceWeather=function(s,m,k,n,g,dt,...)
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
print("Live material work respects the normal and combat frame budgets.")
