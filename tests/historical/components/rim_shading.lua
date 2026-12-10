local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local edge=A.runtime.edges.tracker
local s=A.newState(1729)
local light,options={},{effekt=3,reduced=false}
A.mixLight(light,720,true)
local function draw() edge:draw(s,light,options,1,false) end
draw()
local rim
for family,group in pairs(edge.pool) do
    if family:match("^light") then
        for _,r in pairs(group) do if r.shown then rim=r; break end end
    end
end
assert(rim and rim.t.path=="OverRim","a visible rim is needed for the shading check")
local firstAlpha=rim.alpha
local point,clear=A.edgePoint,A.edgeClear
local projected,clipped=0,0
A.edgePoint=function(...) projected=projected+1; return point(...) end
A.edgeClear=function(...) clipped=clipped+1; return clear(...) end
light.r=.41
s.wet=.1
draw()
assert(rim.red==.41 and rim.alpha>firstAlpha and rim.shown,"lighting must respond on the same draw")
assert(projected==0 and clipped==0,"relighting a fixed rim repeated its contour or clipping work")
light.power=0
draw()
assert(not rim.shown)
light.power=.1
draw()
assert(rim.shown and rim.pass==edge.pass)
local original=edge.geom
local blocked={}
for k,v in pairs(original) do blocked[k]=v end
blocked.blocks={{left=-1000,right=1000,bottom=-1000,top=1000}}
assert(edge:bind(blocked))
draw()
assert(not rim.shown,"an occluded rim reused light from its previous layout")
assert(edge:bind(original))
draw()
assert(rim.shown,"uncovering the tracker must restore the light")
print("Rim relighting reuses geometry, responds to color and wetness, and respects new occluders.")
