local C=dofile("tests/client.lua")
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
SkycoatDB={effectSetupComplete=true,simulationSpeed=0,effectSpeed=100,effekt=3,wischen=false}
local A=C.load()
local R=A.runtime
local s=R.real
A.restoreRunoff(s)
local c=s.runoff.actionbar[1]
c.icicle,c.glaze,c.drift=.08,.3,.7
local other=s.runoff.actionbar[2]
other.drop,other.dropP=.05,.1
s.runoffActive,s.fall=1,.8
local edge=R.edges.actionbar
local bodyCalls,terrainCalls,falls=0,0,0
local runoff=A.drawRunoff
function A.drawRunoff(layer,state,light,fx,reduced,loop,put,...)
    if layer~=edge then return runoff(layer,state,light,fx,reduced,loop,put,...) end
    local function count(target,family,...)
        if family=="icicle" then bodyCalls=bodyCalls+1 end
        if family=="glaze" or family=="sandDrift" then terrainCalls=terrainCalls+1 end
        if family=="fallingIce" then falls=falls+1 end
        return put(target,family,...)
    end
    return runoff(layer,state,light,fx,reduced,loop,count,...)
end
R.nextDraw=0
C.run(.4,120)
local body=assert(edge.pool.icicle and edge.pool.icicle[1])
assert(body.shown and bodyCalls>0)
assert(terrainCalls>0)
bodyCalls,terrainCalls=0,0
C.run(.5,120)
assert(body.shown and bodyCalls==0,"a resting icicle issued "..bodyCalls.." body submissions during snowfall")
assert(terrainCalls==0,"settled dunes and frozen water issued "..terrainCalls.." terrain submissions")
c.drop,c.iceDrop,c.icicle,c.dropP=.08,true,0,.1
for i=1,36 do
    other.drop,other.dropP=.05,.1
    c.dropP=.1+.5*i/36
    C.advance(1/120)
    if edge.pool.fallingIce and edge.pool.fallingIce[1] and edge.pool.fallingIce[1].shown then
        assert(not body.shown,"a detached icicle remained on its hook during another route's flight")
    end
end
assert(not body.shown and falls>=4 and falls<=5,"detached ice should sample at 15 Hz, got "..falls)
print("Resting ice retains its body while flakes and detached ice follow their fast deadlines.")

local plan={}
s.mist=.5
other.drop=.05
for _,t in ipairs({0,.001,.002}) do
    A.planWeatherRender(plan,s,R.edges,SkycoatDB,t,t,1,1,true,t==0,false,false,false)
end
assert(plan.metal and not plan.haze and not plan.transit,
    "a material-only deadline redrew mist and a parcel before their animation samples")
assert(math.abs(plan.fastAt-1/15)<1e-8 and math.abs(plan.softAt-.2)<1e-8)
assert(math.abs(plan.materialAt-.004)<1e-8,"new material should be eligible at 2 ms intervals")
A.planWeatherRender(plan,s,R.edges,SkycoatDB,.004,.004,1,1,false,false,false,false,false)
assert(not plan.metal and plan.nextDue>=1/15-.000001,"an unchanged model scheduled a redundant material frame")

-- Supply a fresh material sample at every step. The three deadlines fall
-- exactly on this synthetic clock, independent of the client's frame rate.
local counts={metal=0,haze=0,air=0,light=0}
plan={}
for i=0,1500 do
    local t=i/1500
    A.planWeatherRender(plan,s,R.edges,SkycoatDB,t,t,1,1,true,i==0,false,true,false)
    if i>0 then
        for key in pairs(counts) do if plan[key] then counts[key]=counts[key]+1 end end
    end
end
assert(counts.metal==500 and counts.haze==5 and counts.light==5 and counts.air==15,
    "material, gentle lighting/mist and airborne motion must keep independent frequencies")
