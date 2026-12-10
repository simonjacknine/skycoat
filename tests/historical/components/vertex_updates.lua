local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local edge=A.newOverhang("tracker")
edge.frame=A.runtime.edges.tracker.frame
edge.geom={blocks={},scale=1}
local function draw(nx,ny,w,h)
    edge.pass=edge.pass+1
    return edge:effectQuad("crystal",1,1,"Icicle1",30,40,nx,ny,w,h,1,1,1,1)
end
local r=assert(draw(.6,.8,10,20))
local t=r.t
local set,calls=t.SetVertexOffset,0
t.SetVertexOffset=function(texture,i,x,y)
    calls=calls+1
    return set(texture,i,x,y)
end
draw(.6,.8,10,30)
assert(t.w==26 and t.h==30)
local v=t.vertices
assert(v[1][1]==18 and v[1][2]==0 and v[4][1]==-18 and v[4][2]==0)
assert(v[2][1]==0 and v[2][2]==6 and v[3][1]==0 and v[3][2]==-6)
print(("growing inclined crystal, identical transverse offsets: %d vertex writes"):format(calls))
assert(calls==2,"height-only growth rewrote the unchanged opposite corners")
draw(0,-1,10,30)
for i=1,4 do assert(v[i][1]==0 and v[i][2]==0) end
assert(r.ny==-1 and t.uv[3]==1 and t.uv[4]==0)
edge.geom.blocks[1]={left=-100,right=100,bottom=-100,top=100}
assert(not draw(.6,.8,10,30),"a retained pose escaped the live clip")
