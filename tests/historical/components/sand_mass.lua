local A={}
for _,name in ipairs({"Live","Scene","Model","ContourModel","Runoff","BrushMaterial"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end
local desert={humidity=.18,sand=.92}
local function run(s,seconds,kind,level,place,dt)
    dt=dt or .1
    for i=1,math.floor(seconds/dt+.5) do
        A.advance(s,720,kind,level,1,dt,true,place and 36 or "unlocated",place)
    end
end
local function leeIndex(s) return s.windX<0 and 1 or 2 end

-- A light storm leaves a shallow shoulder, the medium storm a distinct bank,
-- and the strong storm fills most of the leeward pocket on every frame.
local massRanges={{.21,.43},{.45,.70},{.78,.97}}
local checkedSide={}
for _,seed in ipairs({181,517}) do
    for level,range in ipairs(massRanges) do
        local s=A.newState(seed)
        run(s,20,"sand",level)
        local lee,peak=leeIndex(s),0
        checkedSide[lee]=true
        for key,pair in pairs(s.runoff) do
            local pocket,exposed=pair[lee].drift,pair[3-lee].drift
            assert(pocket>range[1] and pocket<range[2],
                ("level %d, %s: sheltered mass %.3f"):format(level,key,pocket))
            assert(exposed>0 and exposed<pocket*.27,"exposed rims should catch only a little sand")
            peak=math.max(peak,pocket)
        end
        assert(s.drift==peak,"the aggregate must reflect the actual corner mass")
    end
end
assert(checkedSide[1] and checkedSide[2],"exercise airflow from both sides")

local s=A.newState(517)
run(s,20,"sand",3)
local lee=leeIndex(s)
local corner,other=s.runoff.actionbar[lee],s.runoff.actionbar[3-lee]
local full,untouched,shape=corner.drift,other.drift,corner.driftSeed
local material,removed=A.displace(s,"actionbar","outer","drift",lee,.75)
assert(material=="sand" and math.abs(corner.drift-.25*full)<1e-8
    and math.abs(removed-.75*full)<1e-8 and other.drift==untouched)
run(s,5,"sand",3)
assert(corner.drift>full*.60 and corner.drift<full and corner.driftSeed==shape,
    "fresh sand refills the swept pocket in its original footprint")
local retained=corner.drift
run(s,12,"clear")
assert(corner.drift>retained*.80 and corner.driftSeed==shape,
    "a deposited bank should outlast the wind that carried it")
run(s,9,"rain",3)
assert(corner.drift<retained*.05 and other.drift<untouched*.05,"rain washes both real deposits")

local clear=A.newState(517)
run(clear,25,"clear",nil,desert)
assert(clear.drift>.075 and clear.drift<.19 and clear.blow==0 and clear.sandImpact==0,
    "a dry desert keeps its small, still ground-sand bank")
-- Even in a desert, only reported or simulated sandstorms put grains in flight.
for _,kind in ipairs({"clear","unknown","misc","wind","storm","rain","snow","fog","frost","dew"}) do
    for _,place in ipairs({false,desert}) do
        local calm=A.newState(413)
        run(calm,8,kind,3,place)
        assert(calm.sandTravel==0 and calm.sandGust==0,
            kind.." must leave the sand transport clock still")
    end
end
local speedRanges={{.09,.13},{.18,.23},{.29,.35}}
for level,range in ipairs(speedRanges) do
    local air=A.newState(181)
    run(air,12,"sand",level)
    local start,lo,hi=air.sandTravel,1,0
    for i=1,80 do
        local last=air.sandTravel
        run(air,.1,"sand",level)
        assert(air.sandTravel>last,"suspended sand advances smoothly in one direction")
        lo,hi=math.min(lo,air.sandGust),math.max(hi,air.sandGust)
    end
    local cyclesPerSecond=(air.sandTravel-start)/8
    assert(cyclesPerSecond>range[1] and cyclesPerSecond<range[2],"transport speed responds to the tier")
    assert(lo>0 and hi<=1 and hi-lo>.04*level,"gust pressure rises and falls within a storm")
    local last,gust=air.sandTravel,air.sandGust
    run(air,.1,"clear")
    assert(air.sandTravel>last and air.sandGust<gust and air.sandGust>gust*.65,
        "the airborne tail should coast when the weather clears")
    run(air,12,"clear")
    last=air.sandTravel
    run(air,2,"unknown")
    assert(air.sandTravel==last and air.sandGust==0,"when the air has cleared the phase freezes")
end

local fast,slow,repeatable,otherSeed=A.newState(181),A.newState(181),A.newState(181),A.newState(517)
for _,band in ipairs({{1,4},{3,8},{2,4}}) do
    run(fast,band[2],"sand",band[1],nil,.05)
    run(slow,band[2],"sand",band[1],nil,.4)
    run(repeatable,band[2],"sand",band[1],nil,.05)
    run(otherSeed,band[2],"sand",band[1],nil,.05)
end
assert(fast.sandTravel==repeatable.sandTravel and fast.sandGust==repeatable.sandGust
    and fast.drift==repeatable.drift,"a seed should replay the same weather")
assert(math.abs(fast.sandGust-otherSeed.sandGust)>.007,"episodes should have different gust patterns")
assert(math.abs(fast.sandTravel-slow.sandTravel)<.015 and math.abs(fast.sandGust-slow.sandGust)<.06
    and math.abs(fast.drift-slow.drift)<.025,"frame cadence must preserve transport and corner mass")
local shortLull,longLull=A.newState(181),A.newState(181)
for _,world in ipairs({shortLull,longLull}) do
    run(world,8,"sand",3)
    run(world,world==shortLull and .1 or 15,"clear")
    run(world,9,"sand",3)
end
assert(math.abs(shortLull.sandGust-longLull.sandGust)<1e-7,
    "a new episode's pressure pattern should settle even if earlier grains were still aloft")
fast.sandTravel=4095.99
run(fast,.4,"sand",3,nil,.4)
assert(fast.sandTravel>=0 and fast.sandTravel<.2,"the transport counter wraps without growing indefinitely")

local data=A.saveState(fast)
local loaded=A.restoreState(data,9)
local lee=leeIndex(fast)
assert(loaded.sandTravel==fast.sandTravel and loaded.sandGust==fast.sandGust,
    "reloading an active storm must preserve the airborne pose and pressure")
for _,world in ipairs({fast,loaded}) do run(world,7,"sand",2) end
assert(loaded.sandTravel==fast.sandTravel and loaded.sandGust==fast.sandGust
    and loaded.runoff.tracker[lee].drift==fast.runoff.tracker[lee].drift
    and loaded.runoff.tracker[lee].driftSeed==fast.runoff.tracker[lee].driftSeed,
    "the same resumed storm must reach the same corner and transport state")

-- A pre-0.10 save already knows its real sand pressure and corner banks.
local oldPressure=data.sandImpact
data.sandTravel=nil
local legacy=A.restoreState(data,9)
assert(legacy.sandTravel==0 and legacy.sandGust==oldPressure and legacy.drift>0
    and legacy.runoff.tracker[lee].driftSeed==data.runoff.tracker[lee].driftSeed)
data.sandTravel=-19
assert(A.restoreState(data,9).sandTravel==0,"a corrupt saved phase should start at rest")
data.blow=30
local overstated=A.restoreState(data,9)
run(overstated,1,"sand",3)
assert(overstated.drift<=1,"a malformed saved load cannot overfill a corner")
local saturated=A.newState(181)
A.advance(saturated,720,"sand",3,2,60,true,"unlocated")
assert(saturated.blow<=1 and saturated.drift<=1,"even excessive gain must respect the corner capacity")
local last=legacy.sandTravel
A.advance(legacy,720,"unknown",nil,1,21600,true,"unlocated")
assert(legacy.sandTravel>=last and legacy.sandTravel-last<.4 and legacy.sandGust==0,
    "a suspended client has only its remaining airborne sand to coast on")
print("Leeward sand mass, graded gusts, continuous transport, brushing and rain wash passed.")
