local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local edge=A.runtime.edges.tracker
local hash=A.hash
local hashes=0
A.hash=function(...) hashes=hashes+1; return hash(...) end

local function same(a,b)
    return a[1]==b[1] and a[2]==b[2] and a[3]==b[3]
end

local original={edge:effectPlacement(1729,2,9)}
local afterFirst=hashes
assert(afterFirst>0)
assert(same(original,{edge:effectPlacement(1729,2,9)}))
assert(hashes==afterFirst,"redrawing the same snowfall station recalculated its placement")
local resized={edge:effectPlacement(1729,2,5)}
assert(math.abs(resized[1]*5-original[1]*9)<1e-12 and resized[2]==original[2] and resized[3]==original[3])
local newSeed={edge:effectPlacement(1730,2,5)}
assert(not same(newSeed,resized))
assert(not same(original,{A.runtime.edges.minimap:effectPlacement(1729,2,9)}),"each edge has its own salt")
assert(same(original,{edge:effectPlacement(1729,2,9)}),"seed and slot count changes must be reversible")

-- Outer ice, snow and sky use overlapping slot numbers on the same edge.
local state=A.newState(1729)
A.advance(state,720,"snow",3,1,.1,true,-8)
local snow=state.sites.snow[1]
snow.mass=.65
state.sites.frost[1].mass=.4
local light,options={},{effekt=3,reduced=false}
A.mixLight(light,720,true)
local calls=0
A.hash=function(seed,salt)
    if seed==snow.shape and salt==edge.salt+137 then calls=calls+1 end
    return hash(seed,salt)
end
edge:draw(state,light,options,1,false)
local firstDraw=calls
assert(firstDraw>0)
edge:draw(state,light,options,2,false)
assert(calls==firstDraw,"other weather families evicted a stable snow deposit")
print("Seeded placements are reused per edge, family and slot and follow seed and layout changes.")
