local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local edge=A.runtime.edges.tracker
local s,l,options=A.newState(1729),{},{effekt=3,reduced=false}
A.mixLight(l,720,true)
for _,family in ipairs({"snow","wet","frost","dust"}) do
    for _,site in ipairs(s.sites[family]) do site.mass=.8 end
end
local function draw() edge:draw(s,l,options,s.flow,false) end
draw()
local function visible(family)
    for i,r in pairs(edge.pool[family] or {}) do
        if r.shown then return i,r end
    end
end
local wet,drop=visible("water")
assert(wet and visible("ice") and visible("silt") and visible("bank"))
local original=A.edgePoint
local lookups=0
A.edgePoint=function(...) lookups=lookups+1; return original(...) end
s.flow=s.flow+.5
draw()
assert(lookups==0,"stable deposits must not project again when the animation clock advances")
assert(drop.shown and drop.pass==edge.pass)
s.rain,s.flow=1,s.flow+.1
draw()
assert(lookups>0 and visible("incoming"),"falling rain must keep moving above settled material")
local before=drop.w
s.sites.wet[wet].mass=.4
draw()
assert(drop.shown and drop.w<before,"a changing site must update on the current draw")
for _,site in ipairs(s.sites.wet) do site.mass=0; site.ice=0 end
s.rain=0
draw()
assert(not drop.shown and not visible("incoming"))
assert(not edge.visibleGroups.water and not edge.visibleGroups.incoming,"inactive families are still on the sweep")
local originalGeom=edge.geom
edge:hide()
s.sites.wet[wet].mass=.6
edge:bind(originalGeom)
draw()
assert(drop.shown and drop.w<before,"re-show must sample the current coat")
print("Stable edge deposits skip reprojection during animation, respond to edits, retire and rebind.")
