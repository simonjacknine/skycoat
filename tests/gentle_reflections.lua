local C=dofile("tests/client.lua")
C.hour,C.minute,C.day=0,0,false
SkycoatDB={simulationSpeed=0,effectSpeed=100,effekt=3,tracker=true,minimap=false}
local A=C.load()
local R=A.runtime
local s=R.real
for _,site in ipairs(s.sites.wet) do site.mass=.7 end
s.wet,s.glow=.7,.9
C.event("WEATHER_CHANGED")
C.run(.25,120)
local surface,edge=R.surfaces.tracker,R.edges.tracker
local function shown(rows)
    for _,r in pairs(rows or {}) do if r.shown or r.texture and r.texture.shown then return r end end
end
local rows={assert(shown(surface.glints)),assert(shown(surface.stars)),
    assert(shown(edge.pool.waterlight)),assert(shown(edge.pool.stars)),surface.heatHighlight,assert(shown(edge.pool.heatRim))}
local function count(seconds)
    local transitions,previous,x,y={},{},{},{}
    for i,r in ipairs(rows) do
        transitions[i],previous[i],x[i],y[i]=0,r.alpha,r.x,r.y
    end
    for _=1,math.floor(seconds*120) do
        C.advance(1/120)
        for i,r in ipairs(rows) do
            assert(r.x==x[i] and r.y==y[i],"shimmer moved a settled reflection")
            if r.alpha~=previous[i] then transitions[i]=transitions[i]+1; previous[i]=r.alpha end
        end
    end
    return transitions
end
for i,changes in ipairs(count(1)) do
    assert(changes>=3 and changes<=5,"expected gentle opacity samples for family "..i..", got "..changes)
end
C.command("speed 0")
for _,changes in ipairs(count(.5)) do assert(changes==0,"a paused effect clock moved a reflection") end
C.command("motion reduced")
C.command("speed 100")
for _,changes in ipairs(count(.5)) do assert(changes==0,"reduced motion left a shimmer clock running") end
print("Stars and material glints on both renderers sample gentle opacity without moving their painted geometry.")
