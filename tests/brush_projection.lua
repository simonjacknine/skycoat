local C=dofile("tests/client.lua")
local A=C.load()
local sqrt,atan=math.sqrt,math.atan2
local roots,angles=0,0
math.sqrt=function(v) roots=roots+1; return sqrt(v) end
math.atan2=function(y,x) angles=angles+1; return atan(y,x) end
assert(loadfile("Skycoat/BrushView.lua"))("Skycoat",A)

local paths={{len=20,r=9,a=0,cx=850,cy=0},{len=20,r=9,a=0,cx=5,cy=800},
    {len=200,x1=-100,y1=0,x2=100,y2=0,nx=0,ny=1}}
local p={kind="snow",born=0,life=1,nx=0,ny=1,lift=2,reach=5,w=1,h=1,x=0,y=6,q=.4,alpha=1,asset="OverFlake1"}
local edge=setmetatable({geom={segments=paths},routes={},particles={p},particleCount=1,brushUntil=2},A.Overhang)
local writes=0
local function put(_,_,_,_,_,x,y,nx,ny)
    writes=writes+1
    local u=.25
    assert(math.abs(x-(5*u+1.4*math.sin(math.pi*u)*math.sin(5*u+6*p.q)))<1e-10)
    assert(y==6+2*(2*u-u*u)-5*u*u)
    assert(nx==math.cos(p.q*6+u*(1+2*p.q)) and ny==math.sin(p.q*6+u*(1+2*p.q)))
end
edge:drawBrush(.25,1,put)
assert(writes==1)
assert(roots==1 and angles==0,("one snow particle on a straight rail used %d square roots and %d arc angles"):format(roots,angles))
math.sqrt,math.atan2=sqrt,atan
C.command("brush on")
local actual=A.runtime.edges.tracker
actual.drawnState=A.newState(1729)
local x,y,nx,ny=A.edgePoint(actual.geom,"top",.5,8)
collectgarbage("collect")
collectgarbage("stop")
local before=collectgarbage("count")
for i=1,8 do actual:brushBurst("snow",x+nx*3,y+ny*3,nx,ny,12,0,1,false,i) end
local kb=collectgarbage("count")-before
collectgarbage("restart")
assert(actual.brushSpraying and actual.particleSlot)
assert(kb<2,("first sprays on a bound tracker allocated %.2f KiB"):format(kb))
print(("Exact snow-particle pose, disjoint arcs and first spray storage verified (%.2f KiB)."):format(kb))
