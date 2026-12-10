local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local edge=A.runtime.edges.tracker
local s=A.newState(1619)
local light,options={},{effekt=3,reduced=false}
A.mixLight(light,720,true)
for _,site in ipairs(s.sites.frost) do site.mass=.42 end
local function draw() edge:draw(s,light,options,1,false) end
draw()
local slot,r
for i,sprite in pairs(edge.pool.ice) do if sprite.shown then slot,r=i,sprite; break end end
assert(r and r.t.shown)
local site=s.sites.frost[slot]
local originalW,originalH,originalAlpha=r.t.w,r.t.h,r.t.alpha
site.mass=.421
draw()
assert(r.t.alpha>originalAlpha,"the shader must track even small changes in frost")
assert(r.t.w==originalW and r.t.h==originalH,"subpixel frost growth rewrote the texture dimensions")
site.mass=.6
draw()
assert(r.t.w~=originalW or r.t.h~=originalH,"accumulated frost growth never reached the texture")
local g=edge.geom
local blocked={}
for k,v in pairs(g) do blocked[k]=v end
blocked.blocks={{left=-1000,right=1000,bottom=-1000,top=1000}}
assert(edge:bind(blocked))
draw()
assert(not r.t.shown,"old frost geometry is visible across a new obstacle")
assert(edge:bind(g))
draw()
assert(r.t.shown)
site.mass=0
draw()
assert(not r.t.shown,"frost must vanish as soon as it melts")
print("Subpixel frost growth preserves opacity, cumulative size changes, occlusion and melting.")
