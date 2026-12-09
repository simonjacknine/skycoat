local C=dofile("tests/client.lua")
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local edge=A.runtime.edges.actionbar
local state=A.newState(1701)
for i=1,100 do A.advance(state,720,"snow",3,1,.1,true,-8) end
local site=state.sites.snow[1]
site.mass=.65
state.fall=1
local light,options={},{effekt=2,reduced=false}
A.mixLight(light,720,true)
local function draw(clock)
    edge:draw(state,light,options,clock,false)
    return edge.pool.bank[1]
end
local bank=assert(draw(10))
assert(bank.shown)
local height=bank.h
local function flakes()
    local pose={}
    for i,r in pairs(edge.pool.flakes or {}) do if r.shown then pose[i]=r.y end end
    return pose
end
local before=flakes()
assert(next(before),"the scene must exercise falling snow")
site.mass=.6504
state.flow=state.flow+.05
draw(10.00001)
assert(bank.shown and bank.pass==edge.pass and bank.h==height,
    "a slowly changing deposit must stay visible without rebuilding its quad on consecutive draws")
local changed=false
for i,y in pairs(flakes()) do if before[i]~=y then changed=true end end
assert(changed,"retaining a settled site froze airborne flakes")
draw(10.22)
assert(bank.h>height,"small accumulated growth must be drawn by the next sampling period")
height=bank.h
site.mass=.69
draw(10.22001)
assert(bank.h>height,"fast growth was delayed")
site.steam,site.steamShape=.8,site.shape
draw(10.220015)
local plume=edge.pool.snowSteam and edge.pool.snowSteam[1]
assert(plume and plume.shown,"vapor from a settled action-bar ledge must appear on the first melting tick")
site.steam=nil
draw(10.220016)
assert(not plume.shown,"vapor must clear when the source stops")
local alpha,footprint=bank.alpha,bank.w*bank.h
options.effekt=1
draw(10.22002)
assert(bank.alpha==alpha and bank.w*bank.h<footprint,"resizing settled snow must preserve its opacity")
local red=bank.red
A.mixLight(light,1170,false)
draw(10.22003)
assert(bank.red~=red,"a light change must reach retained material immediately")
local x=bank.x
site.shedRemaining=.5
draw(10.22004)
assert(bank.x~=x,"shedding snow must follow its slide immediately")
site.shedRemaining=nil
draw(10.22005)
local oldHeight=bank.h
assert(A.displace(state,"actionbar","outer","snow",1,.0002))
draw(10.22006)
assert(bank.h<oldHeight,"even a light brush stroke must take effect immediately")
assert(A.displace(state,"actionbar","outer","snow",1,1))
draw(10.22007)
assert(not bank.shown,"fully brushed snow was kept for an extra tick")
state.brush=nil
draw(10.22008)
assert(bank.shown)
local unblocked=edge.geom
local blocked={}
for key,value in pairs(unblocked) do blocked[key]=value end
blocked.blocks={{left=bank.x-bank.w,right=bank.x+bank.w,bottom=bank.y-bank.h,top=bank.y+bank.h}}
assert(edge:bind(blocked))
draw(10.22009)
assert(not bank.shown,"new occluders must hide held snow in the same draw")
assert(edge:bind(unblocked))
draw(10.22010)
assert(bank.shown,"clearing an occluder must expose held snow immediately")
height=bank.h
edge:hide()
assert(edge:bind(unblocked))
site.mass=site.mass+.0002
draw(10.22011)
assert(bank.shown and bank.h>height,"reactivated geometry reused a pre-hide snow pose")
print("Slow deposits retain their pose while falling, shedding, brushing, lighting and fast growth update immediately.")
