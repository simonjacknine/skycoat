local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local edge=A.runtime.edges.tracker
local clear,queries=A.edgeClear,0
A.edgeClear=function(...) queries=queries+1; return clear(...) end
local _,y=A.edgePoint(edge.geom,"top",.5,4)
local function fly(x)
    return edge:effectQuad("flakes",1,1,"OverFlake1",x,y+8,0,1,4,4,.8,1,1,1,nil,nil,nil,2,1729)
end
for i=1,40 do assert(fly(i*.025),"test flight needs an open stretch of metal") end
assert(queries<10,"a nearby flake repeated "..queries.." native clip queries on the same straight rail")
local clipped={}
for k,v in pairs(edge.geom) do clipped[k]=v end
clipped.blocks={{left=.5,right=1.5,bottom=y+6,top=y+10}}
edge:bind(clipped)
assert(not fly(.6),"a changed blocker must invalidate the flight clearance")
print("Nearby flight samples retain verified free space until contour geometry changes.")
