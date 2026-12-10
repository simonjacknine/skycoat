local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local state,edge,light=A.newState(1701),A.runtime.edges.tracker,A.runtime.light
local options={effekt=3,reduced=false,blitz=false}
local plan={}
state.wet,state.steam,state.siteSteam=.45,.5,.5
for _,site in ipairs(state.sites.wet) do site.mass,site.steam=.45,.5 end
local bodies=0
local front=edge.frontDeposit
function edge:frontDeposit(family,...)
    if family=="waterFront" then bodies=bodies+1 end
    return front(self,family,...)
end
local function step(time,force)
    state.flow=time
    if A.planWeatherRender(plan,state,A.runtime.edges,options,time,time,1,1,true,force,false,false,false) then
        edge:draw(state,light,options,time,false,true,plan)
    end
end
step(0,true)
assert(bodies>0 and edge.visibleGroups.wetSteam)
bodies=0
local plume
for _,r in pairs(edge.visibleGroups.wetSteam) do if r.shown then plume=r; break end end
local height,changes=plume.h,0
for i=1,120 do
    step(i/120,false)
    if plume.h~=height then height=plume.h; changes=changes+1 end
end
assert(changes>=4 and changes<=5,"site vapor must sample its gentle clock")
assert(bodies==0,"a moving plume repainted its settled source "..bodies.." times")
local changed=state.sites.wet[1]
changed.mass=.8
for i=121,150 do step(i/120,false) end
assert(bodies>0,"local mass change must wake the water coat even if global wetness is unchanged")
print("Site vapor follows its gentle clock while stable underlying material sleeps until a local edit.")
