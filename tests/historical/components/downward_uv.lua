local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local edge=A.newOverhang("tracker")
edge.frame=A.runtime.edges.tracker.frame
edge.geom={blocks={},scale=1}
local function draw(nx,ny,w,h,flip,u0,u1)
    edge.pass=edge.pass+1
    return assert(edge:effectQuad("crystal",1,1,"Icicle1",30,40,nx,ny,w,h,1,1,1,1,false,flip,nil,nil,nil,u0,u1))
end
-- Compare the physical screen point carrying each of the four artwork UVs.
local function expect(r,u,v,x,y)
    local t=r.t
    local uv=t.uv or {0,1,0,1}
    local col=(u==uv[1]) and 0 or 1
    local row=(v==uv[3]) and 0 or 1
    assert(u==uv[col+1] and v==uv[row+3])
    local offset=t.vertices and t.vertices[1+col*2+row] or {0,0}
    local actualX,actualY=t.x+(col-.5)*t.w+offset[1],t.y+(.5-row)*t.h+offset[2]
    assert(math.abs(actualX-x)<1e-8 and math.abs(actualY-y)<1e-8,"artwork moved on the quad")
end
local r=draw(0,-1,8,20)
expect(r,0,0,34,30); expect(r,1,1,26,50)
local api=getmetatable(r.t)
local write,offsets=api.SetVertexOffset,0
api.SetVertexOffset=function(...) offsets=offsets+1; return write(...) end
draw(0,-1,10,22,true,.2,.7)
expect(r,.8,0,35,29); expect(r,1-.7,1,25,51)
assert(offsets==0,"resizing a downward crystal rewrote its four vertex offsets")
local angle=math.pi/4
draw(math.sin(angle),math.cos(angle),10,22)
expect(r,0,0,30-5*math.cos(angle)+11*math.sin(angle),40+5*math.sin(angle)+11*math.cos(angle))
draw(0,-1,10,22)
expect(r,0,0,35,29); expect(r,1,1,25,51)
draw(0,1,10,22)
expect(r,0,0,25,51); expect(r,1,1,35,29)
assert(r.nx==0 and r.ny==1,"the hit test must keep the actual normal")
print("Downward artwork keeps its physical UV positions across flips, atlas crops and contour transitions.")
