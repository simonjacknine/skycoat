local function close(a,b,label)
    assert(math.abs(a-b)<1e-8,("%s: %.10f vs %.10f"):format(label,a,b))
end
local function client(sim,effect)
    SkycoatSurface=nil
    SkycoatDB={simulationSpeed=sim,effectSpeed=effect,effectSetupComplete=true}
    local C=dofile("tests/client.lua")
    C.weather={type=1}
    return C,C.load()
end
for _,sim in ipairs({0,50,100,200}) do
    for _,effect in ipairs({0,100,300}) do
        local C,A=client(sim,effect)
        local R=A.runtime
        for _,mode in ipairs({"live","test day rain heavy"}) do
            C.command(mode)
            local s=mode=="live" and R.real or R.sim
            local start=s.age
            local clock=A.effectClock(C.clock)
            for i=1,80 do C.advance(.05); C.event("WEATHER_CHANGED") end
            close(s.age-start,4*sim/100,mode.." material at "..sim.."/"..effect)
            close(A.effectClock(C.clock)-clock,4*effect/100,mode.." motion")
        end
    end
end

local C,A=client(0,100)
local s=A.runtime.real
A.restoreRunoff(s)
local function flight(key)
    local c=s.runoff[key][1]
    c.pool,c.drop,c.dropP,c.iceDrop,c.solidDrop=.25,.14,.10,true,true
    c.drift,c.slipMass,c.slipP=.30,.08,.2
    c.packets[1]={p=.995,water=.125,ice=0,snow=0,sediment=.023,shape=123,serial=1}
    return c
end
local c,target=flight("tracker"),flight("target")
local function tick(dt) C.clock=C.clock+dt; C.event("WEATHER_CHANGED") end
tick(.1)
assert(c.dropP>.1 and c.slipP>.2 and #c.packets==0,"released ice, grains and water move during material pause")
close(c.pool,.25,"landing before material resumed")
assert(c.ripples and c.ripples[1].age>0,"impact starts a ring in standing water")
local ring=c.ripples[1].age
local p=c.dropP
C.command("speed 0")
tick(.15)
close(c.dropP,p,"paused shard")
close(c.ripples[1].age,ring,"paused ring")
C.event("PLAYER_LOGOUT")
local snapshot=A.restoreState(SkycoatSurface.world,2)
local copy=snapshot.runoff.tracker[1]
snapshot.surfaceC,snapshot.cold,snapshot.rain=0,0,0
A.advanceRunoff(snapshot,.01,0,0,0,nil,true)
close(copy.pool,.375,"restored landing")
close(copy.poolSediment,.023,"restored sediment")
A.advanceRunoff(snapshot,.01,0,0,0,nil,true)
close(copy.pool,.375,"landed exactly once")

C.event("PLAYER_TARGET_CHANGED")
local successor=s.runoff.target[1]
assert(successor~=target,"target change replaced the receiving material site")
local displaced=A.restoreState(A.saveState(s),7)
assert(displaced.retiredCorners and #displaced.retiredCorners==1,"save lost the previous target's pending arrival")
local oldReceiver=displaced.retiredCorners[1]
A.advanceRunoff(displaced,.05,0,0,0,nil,true)
close(oldReceiver.poolSediment,.023,"restored old receiver")
assert(displaced.runoff.target[1].poolSediment==0)
C.command("simulation 100")
tick(.1)
assert(successor.poolSediment==0,"old landing leaked onto the next target")
close(target.poolSediment,.023,"landing belongs to original target")
close(c.poolSediment,.023,"preview-independent live landing")
close(c.dropP,p,"material step moved falling ice while effect paused")
local age=s.age
C.command("speed 300")
C.command("simulation 0")
tick(.03)
close(c.dropP-p,.09/(.43+.23*c.grain),"mid-flight speed change")
close(s.age,age,"paused material")

C.command("motion reduced")
C.command("demo")
tick(.2)
close(A.runtime.scenePlay,.2,"weather chapters advance while material is paused")
close(A.runtime.modelPlay,0,"paused demo material")
close(A.runtime.play,.6,"demo effect clock")
C.command("speed 0")
C.command("simulation 200")
tick(.2)
close(A.runtime.scenePlay,.4,"scene independent of both rates")
close(A.runtime.modelPlay,.4,"reduced-motion material")
close(A.runtime.play,.6,"effect pause in reduced motion")

-- A loading screen can replace a target without another target-change event.
local owner="Creature-original"
function UnitGUID() return owner end
C.command("live")
C.event("PLAYER_ENTERING_WORLD")
C.command("simulation 0")
C.command("speed 100")
flight("target")
tick(.1)
C.event("PLAYER_LEAVING_WORLD")
owner="Creature-successor"
C.event("PLAYER_ENTERING_WORLD")
assert(s.runoff.target[1].pendingShape==nil,"loading screen assigned a pending landing to a different target")

-- A hidden preview suspends even across a short driver sleep; live time
-- continues in the background and owns the character's eventual save.
C.command("simulation 100")
C.command("demo")
tick(.2)
local R=A.runtime
local played,scene,model=R.play,R.scenePlay,R.modelPlay
C.command("off")
C.clock=C.clock+.4
close(A.effectClock(C.clock),played,"hidden preview clock")
C.command("on")
close(R.scenePlay,scene,"preview scene on wake")
close(R.play,played,"preview motion on wake")
close(R.modelPlay,model,"preview material on wake")
local worldAge=R.real.age
local preview=R.sim
tick(.2)
assert(R.real~=preview and R.sim==preview)
C.event("PLAYER_LOGOUT")
assert(SkycoatSurface.world.seed==R.real.seed and SkycoatSurface.world.age>worldAge)
close(R.scenePlay-scene,.2,"resumed scene clock")

-- A control change at the exact same wall timestamp cannot teleport a flight
-- while historically queued material steps are waiting for CPU time.
local B,api=client(100,100)
B.clock=B.clock+12
B.event("WEATHER_CHANGED")
assert(api.liveWorkPending())
local world=api.runtime.real
local observedFlow=world.flow
B.command("simulation 0")
close(world.flow,observedFlow,"material pause during catch-up moved effect phase")

local ordered=api.newState(123)
api.advance(ordered,720,"clear",nil,1,0)
api.restoreRunoff(ordered)
local old=ordered.runoff.target[1]
old.packets[1]={p=.999,water=.12,ice=0,snow=0,shape=10,serial=1}
api.advanceMotion(ordered,.1)
old.packets[1]={p=.999,water=.12,ice=0,snow=0,shape=20,serial=2}
api.retireTargetRunoff(ordered)
api.advanceRunoff(ordered,.1,0,0,0)
assert(old.poolSeed==10,"the earlier deferred arrival sets the original pool footprint")
print("Independent live and preview clocks, in-flight slider changes, deferred and restored landings passed.")
