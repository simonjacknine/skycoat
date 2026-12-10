local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local s=A.newState(1729)
local e=A.runtime.edges.tracker
local light,opts={},{effekt=3,reduced=false}
A.mixLight(light,720,true)
local site=s.sites.snow[1]
site.mass=.90
local function draw(t) e:draw(s,light,opts,t,false) end
draw(1)
local bank,bridge=e.pool.bank[1],e.pool.bridges[1]
assert(bank.shown and bridge.shown)
local anchorReads,clearTests=0,0
local point,clear=A.edgePoint,A.edgeClear
local u=e:effectPlacement(site.shape,1,e.effectSlots(e.geom,"top",24,A.slots),"bank")
A.edgePoint=function(g,face,at,width,...)
    if g==e.geom and face=="top" and at==u and width>1 then anchorReads=anchorReads+1 end
    return point(g,face,at,width,...)
end
A.edgeClear=function(g,x,y,nx,ny,hw,hh)
    if g==e.geom and x==bank.x and y==bank.y and hw==bank.w/2 and hh==bank.h/2 then clearTests=clearTests+1 end
    return clear(g,x,y,nx,ny,hw,hh)
end
draw(1.3)
assert(anchorReads<=2 and clearTests<=1,"the snow base and crust repeated the same contour or clearance test")
assert(bridge.x==bank.x and bridge.y==bank.y and bridge.w==bank.w and bridge.h==bank.h)
local first,baseAlpha=bridge.alpha,bank.alpha
s.melt=.6
draw(1.4)
assert(bridge.shown and bridge.alpha<first and bridge.alpha~=bank.alpha,"the crust must retain its own shading")
assert(bank.alpha==baseAlpha,"melting the crust should preserve the underlying deposit")
site.mass=.03
draw(1.5)
assert(bank.shown and not bridge.shown,"a thin deposit must keep its base after its crust disappears")
print("A snow base and its crust share their footprint while retaining independent shading and visibility.")
