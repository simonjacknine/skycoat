local C=dofile("tests/client.lua")
local A=C.load()
local R=A.runtime
local function close(a,b,what)
    assert(math.abs(a-b)<1e-8,("%s: %.12g vs %.12g"):format(what,a,b))
end
local function tick(dt)
    C.clock=C.clock+dt
    C.event("WEATHER_CHANGED")
end

-- A wiped parcel can collect rain while motion is paused. It can only
-- reappear when the effect clock next carries its original route to the inlet.
C.command("loop")
local s=R.sim
local c=s.runoff.player[1]
local b=c.packets[#c.packets]
C.command("speed 0")
assert(A.displace(s,"player","outer","packetWater",1,1,b.serial))
local pos,lightX=s.flow,R.light.x
for i=1,20 do tick(.3) end
assert(b.water==0,"a loop bead appeared at a frozen route position")
close(s.flow,pos,"loop effect pause")
close(R.light.x,lightX,"loop light moved during effect pause")
C.command("speed 300")
local untilInlet=(1-b.p)*A.period.loop/3
tick(untilInlet-.001)
assert(b.water==0,"a loop bead appeared before reaching its inlet")
tick(.002)
assert(b.water>0,"stored rainfall did not enter the next pass")

-- The loop can close its motion while film and manual material are frozen.
C.command("simulation 0")
C.clock=100.3
C.command("loop")
local film=R.sim.film
C.run(5/3,60)
C.event("WEATHER_CHANGED")
close(R.sim.flow,0,"triple-speed five-second loop seam")
close(R.sim.film,film,"paused loop film")

-- Cross each standalone study's first weather transition with motion paused.
-- These studies retain their existing material-driven weather tracks.
for _,row in ipairs({{"extended",24,"clear"},{"edges",10,"snow"},{"thaw",12,"clear"},
    {"forge",16,"rain"},{"climate-tour",68,"sand"},{"sandstorm",6,"sand"},{"material",24,"rain"}}) do
    C.command("speed 0")
    C.command("simulation 200")
    C.command(row[1])
    local world=R.sim
    local x,y=R.light.x,R.light.y
    for i=1,math.ceil((row[2]+.2)/2) do tick(1) end
    close(world.flow,0,row[1].." frozen flight")
    assert(world.kind==row[3],row[1].." missed its material-time weather change")
    close(R.light.x,x,row[1].." frozen light X")
    close(R.light.y,y,row[1].." frozen light Y")
    C.command("simulation 0")
    C.command("speed 100")
    local age=world.age
    tick(.3)
    assert(world.flow>0,row[1].." flight did not resume")
    close(world.age,age,row[1].." paused material age")
end

local snow=A.newState(479)
A.advance(snow,720,"clear",nil,1,0)
A.restoreRunoff(snow)
local slope=snow.runoff.target[1]
slope.drift,slope.slipMass,slope.slipP=.30,.08,.8
A.advanceMotion(snow,.5)
assert(slope.slipP==1 and slope.sandToe==0)
A.retireTargetRunoff(snow)
A.advanceRunoff(snow,.1,0,0,0,nil,true)
close(slope.sandToe,.08,"landed sand reached its original target")
close(snow.runoff.target[1].sandToe,0,"old sand reached successor")
A.advanceRunoff(snow,.1,0,0,0,nil,true)
close(slope.sandToe,.08,"old sand was counted twice")
local meteor=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(meteor)
SkycoatDB,SkycoatSurface=nil,nil
local sky=meteor.load()
for _,row in ipairs({{"rain","drops","incoming"},{"snow","flakes","flakes"},{"sandstorm","grains","sandStrike"}}) do
    meteor.command("live")
    meteor.command("speed 100")
    meteor.command("test night "..row[1].." heavy")
    meteor.run(.45,60)
    meteor.command("speed 0")
    local world=sky.runtime.sim
    local wind=world.wind
    local snapshots={}
    for _,r in ipairs(sky.runtime.surfaces.tracker[row[2]]) do
        if r.texture and r.texture.shown then snapshots[#snapshots+1]={r.texture,r.texture.x,r.texture.y} end
    end
    assert(#snapshots>0,row[2].." had no moving samples before pause")
    local innerCount=#snapshots
    local families=row[1]=="sandstorm" and {"sandStrike","sandRibbon","sandHop"} or {row[3]}
    for _,edge in pairs(sky.runtime.edges) do
        for _,family in ipairs(families) do
            for _,q in pairs(edge.pool[family] or {}) do
                if q.shown then snapshots[#snapshots+1]={q,q.x,q.y,q.w,q.h} end
            end
        end
    end
    assert(#snapshots>innerCount,row[1].." had no outer airborne samples before pause")
    meteor.run(1,60)
    meteor.event("WEATHER_CHANGED")
    assert(world.wind~=wind,"the material test must vary its wind during the effect pause")
    for _,v in ipairs(snapshots) do
        if v[1].shown then
            close(v[1].x,v[2],row[1].." frozen flight X")
            close(v[1].y,v[3],row[1].." frozen flight Y")
            if v[4] then
                close(v[1].w,v[4],row[1].." frozen flight width")
                close(v[1].h,v[5],row[1].." frozen flight height")
            end
        end
    end
    local saved=sky.restoreState(sky.saveState(world),1)
    close(saved.frozenAir.wind,wind,"frozen wind after reload")
    close(saved.wind,world.wind,"evolving wind after reload")
    sky.advanceMotion(saved,.1)
    assert(not saved.frozenAir)
end
-- ADDON_LOADED / PLAYER_LOGIN can paint before PLAYER_ENTERING_WORLD. A
-- confirmed new owner must not see the saved target or receive its landing.
local savedTarget=sky.newState(1701)
sky.advance(savedTarget,720,"clear",nil,1,0)
sky.restoreRunoff(savedTarget)
local previous=savedTarget.runoff.target[1]
previous.pool=.2
previous.packets[1]={p=.999,water=.13,ice=0,snow=0,sediment=.025,serial=1,shape=10}
sky.advanceMotion(savedTarget,.1)
SkycoatSurface={world=sky.saveState(savedTarget),targetOwner="old"}
SkycoatDB={simulationSpeed=100,effectSpeed=0}
local login=dofile("tests/client.lua")
login.clock=2000
function UnitGUID() return "new" end
local loaded=login.load()
local newTarget=loaded.runtime.real.runoff.target[1]
assert(newTarget.pool==0 and not newTarget.pendingShape,"first login paint reused a confirmed different target")
login.run(.5,60)
close(newTarget.poolSediment,0,"old sediment appeared on the new login target")
login.command("speed 100")
login.command("test night snow heavy")
close(loaded.runtime.light.moon,1,"manual mode has its own effect-clock origin at high uptime")
print("Preview clocks, frozen particle poses and light, analytic launch, loop seam and retired target landings tested.")
