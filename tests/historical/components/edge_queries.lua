local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local anchor=C.native(UIParent,"Frame",100,750,180,80)
local source={owner=anchor,anchor=anchor,segments={},blocks={},disks={{x=32,y=-12,r=3}},innerRadius=3}
for i=1,20 do
    source.segments[i]={x1=i*8-80,y1=28,x2=i*8-74,y2=28,nx=0,ny=1,face="top",room=i}
    source.blocks[i]={left=-12,right=12,bottom=-24-i,top=-23-i}
end
source.segments[21]={cx=-24,cy=4,r=10,a=0,b=math.pi/2,face="bottom"}
source.blocks[21]={left=4,right=8,bottom=4,top=8}
local function resolve()
    return assert(A.resolveEdges("tracker",nil,nil,nil,{tracker={geometry=source,obstacles={}}}))
end
local function countReads(rows,field)
    local reads=0
    for _,row in ipairs(rows) do
        local value=row[field]
        row[field]=nil
        setmetatable(row,{__index=function(_,key)
            if key==field then reads=reads+1; return value end
        end})
    end
    return function() return reads end
end

local function rejected()
    return not A.resolveEdges("tracker",nil,nil,nil,{tracker={geometry=source,obstacles={}}})
end
local seg=source.segments[1]
seg.nx,seg.ny=1,0
assert(rejected(),"a horizontal rail cannot have a parallel outward normal")
seg.y2=seg.y1+seg.x2-seg.x1
seg.nx,seg.ny=-math.sqrt(.5),math.sqrt(.5)
assert(resolve(),"a perpendicular diagonal normal is valid")
seg.y2,seg.ny=seg.y1,1
source.segments[1].nx=nil
assert(rejected(),"a missing normal must never reach runoff or wind rendering")
source.segments[1].nx=0
source.blocks[1].right=nil
assert(rejected(),"incomplete occlusion boxes must fail during layout resolution")
source.blocks[1].right=12
local g=resolve()
local far={}
for i=1,20 do far[i]=g.blocks[i] end
local readLeft=countReads(far,"left")
for i=1,10 do assert(A.edgeClear(g,0,24+i,0,1,2,1)) end
assert(readLeft()==0,"upper-edge sprites scanned the rectangles below the entire query")

local readLength=countReads(g.groups.top,"len")
local x,y,nx,ny,w,room=A.edgePoint(g,"top",.95,2)
assert(x==77 and y==28 and nx==0 and ny==1 and w==2 and room==19,"a shared segment endpoint belongs to the earlier ledge")
local first=readLength()
x,y,nx,ny,w,room=A.edgePoint(g,"top",.95,4,-3)
assert(x==75 and y==28 and nx==0 and ny==1 and w==4 and room==19,"the same station still applies its new width and slide")
assert(readLength()-first<4,"resampling one station with a new width walked across its previous ledges")

local diagonal=math.sqrt(.5)
x,y,nx,ny,w=A.edgePoint(g,"bottom",.5,2)
assert(math.abs(nx-diagonal)<1e-12 and math.abs(ny-diagonal)<1e-12)
assert(math.abs(x-(-24+10*diagonal))<1e-12 and math.abs(y-(4+10*diagonal))<1e-12 and w==2)
local plain={groups={top={length=20,
    {len=5,x1=0,y1=0,x2=5,y2=0,nx=0,ny=1,room=1},
    {len=15,x1=20,y1=0,x2=35,y2=0,nx=0,ny=1,room=2},
}}}
assert(select(6,A.edgePoint(plain,"top",.5,1))==2)
plain.groups.top[1].len,plain.groups.top[2].len=15,5
assert(select(6,A.edgePoint(plain,"top",.5,1))==1,"a mutable group must use its current segment lengths")
assert(not A.edgePoint(g,"side",.5,1) and not A.edgePoint(g,"missing",.5,1))
local last=plain.groups.top[2]
plain.groups.top={plain.groups.top[1],nil,last,last,length=100}
local ok,point=pcall(A.edgePoint,plain,"top",.9,1)
assert(ok and not point,"a gap ends a caller-supplied segment list")

local function check(geometry)
    assert(not A.edgeClear(geometry,3,10,diagonal,diagonal,4,.25))
    assert(not A.edgeClear(geometry,2,2,diagonal,diagonal,4,.25)) -- intersects the inner disk
    assert(not A.edgeClear(geometry,0,-32,0,1,1,.25))
    assert(A.edgeClear(geometry,0,-45,0,1,1,.5))
    assert(A.edgeClear(geometry,2,6,0,1,2,1)) -- tangent to the blocker
    assert(not A.edgeClear(geometry,2.000001,6,0,1,2,1))
    assert(A.edgeClear(geometry,38,-12,0,1,3,1)) -- tangent to the offset disk
    assert(not A.edgeClear(geometry,37.999999,-12,0,1,3,1))
    assert(A.edgeClear(geometry,32+4.01*.6,-12+4.01*.8,.6,.8,6,1))
    assert(not A.edgeClear(geometry,32+3.99*.6,-12+3.99*.8,.6,.8,6,1))
    assert(A.edgeClear(geometry,5,0,0,1,2,1)) -- tangent to the inner disk
    assert(not A.edgeClear(geometry,4.999999,0,0,1,2,1))
    assert(A.edgeClear(geometry,10,10,diagonal,diagonal,4,.25),"overlapping AABBs can have disjoint rotated quads")
end
check(g)
check(source) -- callers can also pass a plain, mutable collision description
for _,contact in ipairs({
    {x=6,y=9,ny=1},    -- lower side of the quad touches the top edge of the box
    {x=0,y=-25,ny=-1}, -- upper side of the quad touches the bottom edge of the box
}) do
    local geometry={owner=anchor,anchor=anchor,segments=source.segments,blocks={
        {left=-12,right=12,top=contact.y-contact.ny,bottom=contact.y-contact.ny},
        {left=40,right=44,top=50,bottom=-50},
    }}
    local ordered=assert(A.resolveEdges("tracker",nil,nil,nil,{tracker={geometry=geometry,obstacles={}}}))
    for _,offset in ipairs({-1e-9,0,1e-9}) do
        local y=contact.y+offset*contact.ny
        for _,nx in ipairs({0,.6}) do
            local ny=(nx==0 and 1 or .8)*contact.ny
            assert(A.edgeClear(ordered,contact.x,y,nx,ny,2,1)==A.edgeClear(geometry,contact.x,y,nx,ny,2,1))
        end
        assert(A.edgeClear(ordered,contact.x,y,0,contact.ny,2,1)==(offset>=0),
            "an ordered scan must preserve touching and crossing on both sides")
    end
end
local square={blocks={{left=-2,right=2,bottom=-2,top=2}}}
local readAligned=countReads(square.blocks,"left")
assert(not A.edgeClear(square,0,0,0,-1,3,1) and readAligned()==1,
    "a world-axis projection reread the block's left edge")
assert(A.edgeClear(square,3,0,-1,0,3,1) and not A.edgeClear(square,3-1e-6,0,-1,0,3,1))
assert(not A.edgeClear(square,0,0,1,0,0,0) and A.edgeClear(square,2,0,1,0,0,0))
assert(not A.edgeClear(square,0,0,1,1e-12,3,1))
local thin={blocks={{left=-1,right=-.9,bottom=-1,top=1}}}
assert(A.edgeClear(thin,-1.9,0,0,1,.9,.2),
    "subpixel tangency must agree with the centered projection even when adding half-width rounds inward")
local dot={blocks={},disks={{x=0,y=0,r=5}}}
assert(A.edgeClear(dot,5,6,0,-1,2,2) and not A.edgeClear(dot,5,6-1e-6,0,-1,2,2),
    "the nearest quad corner is tangent at a 3-4-5 distance")
assert(A.edgeClear(dot,7,0,-1,0,4,2) and not A.edgeClear(dot,7-1e-6,0,-1,0,4,2))
local copy={}
for k,v in pairs(g) do copy[k]=v end
copy.blocks={{left=40,right=60,bottom=18,top=22}}
assert(not A.edgeClear(copy,50,20,0,1,1,1),"a shallow geometry copy must honor its replacement blockers")
local blocker=copy.blocks[1]
copy.blocks={source.blocks[1],nil,blocker,blocker}
local clear
ok,clear=pcall(A.edgeClear,copy,50,20,0,1,1,1)
assert(ok and clear,"a gap ends a caller-supplied blocker list")
g.blocks[#g.blocks+1]={left=64,right=68,bottom=18,top=22}
assert(not A.edgeClear(g,66,20,0,1,1,1),"an appended blocker must participate immediately")
g.blocks[#g.blocks]=nil
source.blocks[21]={left=44,right=48,bottom=4,top=8}
source.disks[1].x=52
local changed=resolve()
assert(not A.sameEdges(g,changed))
assert(not A.edgeClear(g,6,6,0,1,1,1) and A.edgeClear(changed,6,6,0,1,1,1))
assert(A.edgeClear(g,46,6,0,1,1,1) and not A.edgeClear(changed,46,6,0,1,1,1))
assert(not A.edgeClear(g,32,-12,0,1,1,1) and A.edgeClear(changed,32,-12,0,1,1,1))
assert(not A.edgeClear(source,52,-12,0,1,1,1) and A.edgeClear(source,6,6,0,1,1,1))
print("Resolved edge queries skip distant obstacles and repeated segment walks while preserving contact boundaries.")
