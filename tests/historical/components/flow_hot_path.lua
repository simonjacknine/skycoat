local C=dofile("tests/client.lua")
local sin,cos,sqrt=math.sin,math.cos,math.sqrt
local sines,cosines,roots=0,0,0
math.sin=function(x) sines=sines+1; return sin(x) end
math.cos=function(x) cosines=cosines+1; return cos(x) end
math.sqrt=function(x) roots=roots+1; return sqrt(x) end
local A=dofile("tests/historical/contour_fixture.lua")(C)
math.sin,math.cos,math.sqrt=sin,cos,sqrt

-- The left rail goes from (-30,20) to (-60,20) and then down forty units.
local rim={left=-60,right=60,bottom=-20,top=20}
local wall={left=-62,right=-58,bottom=4,top=12}
local single={uiShape="rect",width=120,height=40,rim=rim,segments={},blocks={wall}}
local repeated={uiShape="rect",width=120,height=40,rim=rim,segments={},blocks={}}
for i=1,80 do repeated.blocks[i]=wall end
local retained=A.runoffPaths("tracker",repeated)
local function open(route,d)
    return select(5,A.runoffPoint(route,d/route.length))
end
assert(#retained==2 and #retained[1].covered==1 and not open(retained[1],42) and open(retained[1],62))
local shifted={uiShape="rect",width=120,height=40,rim=rim,segments={},blocks={
    {left=-62,right=-58,bottom=-12,top=-4},
    {left=-62,right=-58,bottom=-8,top=0},
}}
local changed=A.runoffPaths("tracker",shifted)
assert(#changed[1].covered==1 and changed[1].covered[1][1]==50 and changed[1].covered[1][2]==62)
assert(open(changed[1],42) and not open(changed[1],62) and open(changed[1],63))
assert(not open(retained[1],42) and open(retained[1],62),"a later clip changed the previously returned route")
assert(open(retained[2],42) and open(changed[2],62),"clips from the opposite side leaked into the exposed rail")

local header={anchorAtlas="ui-questtracker-primary-objective-header",width=300,height=40,segments={},blocks={}}
local smallHeader={anchorAtlas="ui-questtracker-secondary-objective-header",width=92,height=28,segments={},blocks={}}
local normal=A.runoffPaths("tracker",header)
local atan2,nested=math.atan2,false
math.atan2=function(y,x)
    if not nested then nested=true; A.runoffPaths("tracker",smallHeader) end
    return atan2(y,x)
end
local concurrent=A.runoffPaths("tracker",header)
math.atan2=atan2
assert(#concurrent==2 and concurrent[1].length==normal[1].length and concurrent[2].length==normal[2].length,
    "a nested build overwrote the active outline's corners")

local function clipKB(g)
    A.runoffPaths("tracker",g)
    collectgarbage("collect")
    collectgarbage("stop")
    local before=collectgarbage("count")
    for i=1,30 do A.runoffPaths("tracker",g) end
    local perBuild=(collectgarbage("count")-before)/30
    collectgarbage("restart")
    return perBuild
end
local smallKB,manyKB=clipKB(single),clipKB(repeated)

local edge=dofile("tests/historical/minimap_fixture.lua")(A)
local route=edge.routes[1]
local x,y,nx,ny,visible,room=A.runoffPoint(route,1)
sines,cosines=0,0
for i=1,256 do
    local xx,yy,nnx,nny,v,r=A.runoffPoint(route,1.1)
    assert(xx==x and yy==y and nnx==nx and nny==ny and v==visible and r==room)
    A.runoffPoint(route,0)
end
local endpointTrig=sines+cosines

-- Submit through the real sand renderer, omitting WoW texture creation so
-- allocation and trigonometry here belong to geometry and flight sampling.
local state=A.newState(1701)
state.kind,state.blowSeed,state.blow,state.sandGust="sand",793,1,1
local count,checksum=0,0
local function submit(_,family,slot,layer,asset,px,py,normalX,normalY,w,h,alpha)
    assert(math.abs(normalX*normalX+normalY*normalY-1)<1e-9)
    count=count+1
    checksum=checksum+px+.3*py+.2*normalX+normalY+.1*w+.05*h+alpha
end
local function storm(frames)
    for i=1,frames do
        state.sandTravel=i/24
        state.windX=i%97<48 and 1 or -1
        A.drawSandWind(edge,state,1,false,submit)
    end
end
storm(100)
count,checksum,roots,sines,cosines=0,0,0,0,0
collectgarbage("collect")
collectgarbage("stop")
local before=collectgarbage("count")
storm(2048)
local windKB=collectgarbage("count")-before
collectgarbage("restart")
assert(count>2048)
local quads,sum,windRoots,windTrig=count,checksum,roots,sines+cosines
local fresh=A.newOverhang("minimap")
assert(fresh:bind(edge.geom))
collectgarbage("stop")
local beforeFirst=collectgarbage("count")
A.drawSandWind(fresh,state,1,false,submit)
local firstKB=collectgarbage("count")-beforeFirst
collectgarbage("restart")
print(("Flow geometry: 1/80 overlapping blockers %.3f/%.3f KiB per bind, %d fixed-end trig calls, "..
    "%d quads (sum %.6f), %d wind roots, %d wind trig calls, %.3f KiB over 2048 draws, %.3f KiB on first wind after binding.")
    :format(smallKB,manyKB,endpointTrig,quads,sum,windRoots,windTrig,windKB,firstKB))
assert(manyKB-smallKB<.2,"overlapping blockers allocated discarded clip intervals on every bind")
assert(endpointTrig==0,"fixed contacts on an unchanged circular runoff route repeated trigonometry")
assert(windRoots<quads*.5,"circular wind quads took square roots even when they already fit")
assert(windKB<2,"drawing successive gusts allocated new per-flight scratch")
assert(firstKB<.2,"the first sand flight built its lanes inside the draw")
