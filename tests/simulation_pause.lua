local C=dofile("tests/client.lua")
C.weather={type=2}
SkycoatDB={enabled=false,simulationSpeed=50}
local A=C.load()
local state=A.runtime.real
local function close(a,b) assert(math.abs(a-b)<1e-8,("%g vs %g"):format(a,b)) end
local calls={}
local advance=A.advance
A.advance=function(s,m,k,n,g,dt,...)
    if s==state and dt>0 then calls[#calls+1]={k,dt} end
    return advance(s,m,k,n,g,dt,...)
end

-- A report can arrive before a whole tick. Attribute that fraction to the old weather.
C.clock=.125
C.weather={type=1}
C.event("WEATHER_CHANGED")
assert(#calls==1 and calls[1][1]=="snow" and calls[1][2]==.0625)
C.clock=.25
C.command("simulation 0")
assert(#calls==2 and calls[2][1]=="rain" and calls[2][2]==.0625)
local flow,age,episode=state.flow,state.age,state.episode
C.clock=4.25
C.weather={type=3}
C.event("WEATHER_CHANGED")
assert(#calls==2 and state.flow>flow and state.age==age and state.episode==episode)
C.clock=10.25
C.command("simulation 50")
for i=1,2 do C.clock=C.clock+.125; C.event("WEATHER_CHANGED") end
assert(#calls==3 and calls[3][1]=="sand" and calls[3][2]==.125)
close(state.age,.125)

-- Interrupt the frame-budgeted catch-up, save it while paused, then reload.
C.clock=C.clock+20
C.event("WEATHER_CHANGED")
assert(A.liveWorkPending())
C.command("simulation 0")
C.event("PLAYER_LOGOUT")
local pending=SkycoatSurface.pending.entries[1]
assert(pending.materialOnly and pending.steps==23 and pending.dt==.4)
flow,age=state.flow,state.age
C=dofile("tests/client.lua")
C.clock,C.weather=500,{type=3}
A=C.load()
state=A.runtime.real
assert(SkycoatDB.simulationSpeed==0 and not A.liveWorkPending())
close(state.flow,flow)
C.clock=600
C.event("WEATHER_CHANGED")
close(state.age,age)
close(state.flow,flow+100*(.24+.78*state.wind))

local replayed=0
advance=A.advance
A.advance=function(s,m,k,n,g,dt,day,thermal,ambient,materialOnly)
    local oldFlow,oldSand=s.flow,s.sandTravel
    advance(s,m,k,n,g,dt,day,thermal,ambient,materialOnly)
    if materialOnly then
        if dt==pending.dt then replayed=replayed+1 end
        assert(s.flow==oldFlow and s.sandTravel==oldSand,"replayed material moved particles twice")
    end
end
C.command("simulation 100")
for i=1,40 do C.clock=C.clock+.03125; C.event("WEATHER_CHANGED") end
assert(replayed==23 and not A.liveWorkPending())
close(state.age,age+23*.4+40*.03125)
A.advance=advance

-- Both sliders count real seconds independently, including while effects pause.
C.command("simulation 50")
C.command("speed 200")
age=state.age
local clock=A.effectClock(C.clock)
for i=1,2 do C.clock=C.clock+.125; C.event("WEATHER_CHANGED") end
close(state.age-age,.125)
close(A.effectClock(C.clock)-clock,.5)
C.clock=C.clock+.0625
C.event("WEATHER_CHANGED")
C.command("speed 0")
close(state.age-age,.125)
age,flow=state.age,state.flow
C.clock=C.clock+2
C.event("WEATHER_CHANGED")
C.event("PLAYER_LOGOUT")
local credited=state.age-age
for _,entry in ipairs(SkycoatSurface.pending and SkycoatSurface.pending.entries or {}) do
    credited=credited+entry.steps*entry.dt
end
close(credited,1.03125)
assert(state.flow==flow)

C.command("speed 100")
C.command("on")
C.command("thaw")
C.run(18,20)
local R=A.runtime
close(R.modelPlay,9)
assert(R.sim.kind=="snow")
C.command("simulation 0")
C.run(2,20)
close(R.modelPlay,9)
close(R.play,20)
C.command("simulation 200")
C.run(2,20)
close(R.modelPlay,13)
assert(R.sim.kind=="clear")

C.command("loop")
C.run(1,20)
close(R.modelPlay,2)
local film=R.sim.film
C.command("simulation 0")
C.run(1,20)
assert(R.sim.film==film)
close(R.sim.loopSampledAt,2)
close(R.sim.flow,.4)
C.command("test night snow heavy")
C.run(1,20)
assert(R.manual.kind=="snow" and R.sim.kind=="rain" and R.sim.film==nil)
C.command("simulation 100")
C.run(.1,20)
assert(R.sim.kind=="snow")
print("Simulation pause, weather boundaries, reload, queued steps, independent effect playback and scripted previews passed.")
