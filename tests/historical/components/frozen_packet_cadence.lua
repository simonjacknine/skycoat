local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local state,edge,light=A.newState(1701),A.runtime.edges.tracker,A.runtime.light
A.restoreRunoff(state)
local pair=state.runoff.tracker
pair[1].packets[1]={p=.12,ice=.12,water=0,snow=0,serial=1,shape=912,steam=.4}
pair[2].drop,pair[2].dropP=.08,.3
local options={effekt=3,reduced=false,blitz=false}
local plan={}
state.runoffActive,state.steam=1,.4
local submits=0
local runoff=A.drawRunoff
function A.drawRunoff(e,s,l,fx,reduced,loop,put,p)
    return runoff(e,s,l,fx,reduced,loop,function(o,family,...)
        if family=="pinnedIce" then submits=submits+1 end
        return put(o,family,...)
    end,p)
end
local function step(time,force)
    state.flow=time
    pair[2].dropP=.3+time*.15
    if A.planWeatherRender(plan,state,A.runtime.edges,options,time,time,1,1,true,force,false,false,false) then
        edge:draw(state,light,options,time,false,true,plan)
    end
end
step(0,true)
assert(edge.visibleGroups.pinnedIce and edge.visibleGroups.passSteam)
submits=0
local plume=assert(edge.pool.passSteam[1])
local function plumeUpdates(first,last)
    local changes,height=0,plume.h
    for i=first,last do
        step(i/120,false)
        assert(plume.shown)
        if plume.h~=height then height=plume.h; changes=changes+1 end
    end
    return changes
end
local changes=plumeUpdates(1,120)
assert(changes>=4 and changes<=5,"nearby flights changed the vapor cadence")
assert(submits==0,"a frozen runoff bead resubmitted its body "..submits.." times while other material moved")
pair[2].drop=0
changes=plumeUpdates(121,240)
assert(changes>=4 and changes<=5 and submits==0,"a parked parcel's vapor needs an independent gentle deadline")
pair[1].packets[1].water=.03
for i=241,265 do step(i/120,false) end
assert(submits>0 and edge.visibleGroups.runnel,"thawing a parked bead must restore the liquid pose")
print("Frozen runoff beads retain their bodies through nearby flights and wake on thaw.")
