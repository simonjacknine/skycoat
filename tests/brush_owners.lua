local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local edges=A.runtime.edges
local map=A.newSurface("minimap")
assert(map:bind(A.findSurface("minimap")))
local surfaces={tracker=A.runtime.surfaces.tracker,minimap=map}
local state,light=A.newState(1729),{}
local options={effekt=2,reduced=true,wischen=true}
A.mixLight(light,720,true)
A.advance(state,720,"clear",nil,1,0,true)
state.condensation,state.glow=.81,.6
for _,site in ipairs(state.sites.snow) do site.mass,site.shape=.86,793 end
state.sites.dust[1].mass=.8
local function draw(s)
    for _,surface in pairs(surfaces) do surface:draw(s,light,options,1,false,true) end
    for _,key in ipairs({"tracker","target","actionbar"}) do edges[key]:draw(s,light,options,1,false,true) end
end
draw(state)
local inner,other=surfaces.tracker.snow[1],surfaces.minimap.snow[1]
local original=inner.alpha
local otherAlpha,otherX,otherSize=other.alpha,other.x,other.size
assert(original>0 and otherAlpha>0)
assert(A.displace(state,"tracker","inner","snow",1,1)=="snow")
local lookup=A.brushedSite
local untouched,touched=0,0
A.brushedSite=function(s,key,layer,...)
    if key=="tracker" and layer=="inner" then touched=touched+1 else untouched=untouched+1 end
    return lookup(s,key,layer,...)
end
local target=edges.target
local retained=0
local retain=target.retainFamily
target.retainFamily=function(self,family)
    if family=="heatRim" then retained=retained+1 end
    return retain(self,family)
end
draw(state)
assert(inner.alpha==0 and other.alpha==otherAlpha and other.x==otherX and other.size==otherSize)
local offOwner,localReads,metal=untouched,touched,retained
print(("one inner wipe, 2 surfaces and 3 native edges: %d unrelated local reads, %d affected reads, %d retained target metal passes"):format(untouched,touched,retained))

-- Persistence includes only the original sparse phase/owner records.
local saved=A.saveState(state)
assert(next(saved.brush)=="phases" and next(saved.brush,"phases")==nil)
local cell=saved.brush.phases[1]
assert(next(cell)==7 and next(cell,7)==nil and cell[7].snow==0)
local restored=A.restoreState(saved,9)
untouched,touched=0,0
draw(restored)
local restoredReads=untouched
assert(inner.alpha==0 and other.alpha==otherAlpha and touched>0)

-- One owner's dust can disappear while another owner's snow is still missing.
assert(A.displace(restored,"minimap","inner","dust",1,1)=="sand")
draw(restored)
assert(surfaces.minimap.dust[1].alpha==0)
restored.sites.dust[1].mass=0
A.cleanBrushedSites(restored)
untouched=0
draw(restored)
local cleanedReads=untouched
assert(inner.alpha==0 and restored.brush and not restored.brush.dust)

-- Hand-built legacy tables may also be edited in place between two draws.
local legacy=A.newState(1729)
legacy.sites.snow[1].mass,legacy.sites.snow[1].shape=.86,793
local manual={[1]={[7]={snow=0,wet=0,glaze=0}}}
legacy.brush={phases=manual}
draw(legacy)
assert(inner.alpha==0 and other.alpha>0)
manual[1][6]={snow=0,wet=0,glaze=0}
manual[1][7]=nil
draw(legacy)
assert(inner.alpha==original and other.alpha==0,"mutable legacy brush lost an owner change")

assert(offOwner==0 and restoredReads==0 and cleanedReads==0,"another owner's brush caused local material lookups")
assert(localReads<=A.slots*5,"the inner draw resampled snow, dust, water, glaze or film it had just inspected")
assert(metal==1,"brushing a distant surface discarded the target's retained metal")
