local C=dofile("tests/client.lua")
local A=C.load()
C.command("seed 1701")
C.command("test nacht schnee stark")
C.run(35,12)
local s=A.runtime.sim
local chosen=1
for i,site in ipairs(s.sites.snow) do
    if site.mass>s.sites.snow[chosen].mass then chosen=i end
end
local before=s.sites.snow[chosen].mass
assert(before>.1)
local surfaces=A.runtime.surfaces
local function widths(level)
    C.command("effekt "..level)
    assert(A.runtime.sim==s and s.sites.snow[chosen].mass==before)
    return surfaces.minimap.snow[chosen].size,surfaces.tracker.snow[chosen].size
end
local a,d=widths("leicht")
local b,e=widths("mittel")
local c,f=widths("stark")
assert(a<b*.85 and c>b*1.25 and d<e*.85 and f>e*1.25,
    "profiles should change the footprint of snow on both masked frame surfaces")
local x,y=widths("mittel")
assert(x==b and y==e,"reselecting Balanced must restore the exact same painted deposit")
print("Visual snow coverage changes across all three profiles at identical weather and material mass.")
