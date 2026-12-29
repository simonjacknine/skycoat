local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local temp,ambient=18,nil
A.readZoneClimate=function() return temp,"Test","map",ambient end
local R=A.runtime
local function weather(id)
    C.weather={type=id,intensity=1}
    C.event("WEATHER_CHANGED")
end
local steps,draws=0,0
local advance,update=A.advanceWeather,A.profileRenderer.update
A.advanceWeather=function(...) steps=steps+1; return advance(...) end
A.profileRenderer.update=function(self,...)
    draws=draws+1
    return update(self,...)
end
weather(0)
C.run(60,60)
local reads=C.reads
steps,draws=0,0
C.run(20,60)
assert(steps<=6 and draws==0,steps.." idle steps, "..draws.." draws")
assert(C.reads-reads>=4)
C.weather.type=1 -- no WEATHER_CHANGED
C.run(6,60)
assert(R.real.rain>.9 and draws>0)
C.command("simulation 25")
C.run(12,60)
steps,draws=0,0
local wakes=0
for _=1,20*60 do
    local before=R.realAt
    C.advance(1/60)
    if R.realAt~=before then wakes=wakes+1 end
end
assert(wakes<=60,wakes.." unnecessary slow-clock wakes")
assert(steps>=48 and steps<60 and draws<=steps+1,steps.." slow steps, "..draws.." draws")
C.command("simulation 100")
weather(0)
C.run(110,60)
assert(R.nextDraw==math.huge)
ambient={fog=.75}
C.run(8,60)
assert(R.real.mist>.65)
ambient=nil
C.run(30,60)
temp=-12
C.run(12,60)
assert(R.real.frost>0)
