local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local A=dofile("tests/historical/contour_fixture.lua")(C)
local state=A.newState(1729)
for i=1,120 do A.advance(state,720,"snow",3,1,.1,true,-10) end
local edge=A.runtime.edges.tracker
local surface=A.runtime.surfaces.tracker
local db={effekt=3,reduced=true,wischen=true}
local light={}
A.mixLight(light,720,true)
local function draw()
    edge:draw(state,light,db,0,false)
    surface:draw(state,light,db,0,false)
end
local cap=state.sites.snow[1]
local firstSeed=cap.shape
local left,right,outerLeft,outerRight=1,0,1,0
for n=1,30 do
    cap.mass,cap.shape=.8,A.hash(firstSeed,n*177)
    draw()
    local inner,outer=surface.snow[1].u,edge.placements.bank[1].u
    left,right=math.min(left,inner),math.max(right,inner)
    outerLeft,outerRight=math.min(outerLeft,outer),math.max(outerRight,outer)
    cap.mass=.9
    draw()
    assert(inner==surface.snow[1].u and outer==edge.placements.bank[1].u,"growing material moved")
end
assert(right-left>.4 and outerRight-outerLeft>.6,"new deposits stayed in the old slot")
local function count(name)
    local n=0
    for _,r in pairs(edge.pool[name] or {}) do if r.shown then n=n+1 end end
    return n
end
for _,kind in ipairs({"snow","wet","dust"}) do
    for i,site in ipairs(state.sites[kind]) do site.mass,site.shape=.85,A.hash(i,53) end
    state[kind]=.85
end
for tier=1,3 do
    db.effekt=tier
    draw()
    for _,family in ipairs({"snowPocket","sandPocket","rainPocket"}) do
        assert(count(family)==({1,2,4})[tier],family.." did not follow intensity on a clear ledge")
    end
end
print("Seeded material births move around a ledge, retained sites stay fixed, and all three pocket counts follow intensity.")
