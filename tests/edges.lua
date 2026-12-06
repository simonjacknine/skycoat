local C=dofile("tests/client.lua")
local A=C.load()
local function shown(edge)
    local n=0
    for _,r in ipairs(edge.frame.textures) do if r.shown then n=n+1 end end
    return n
end
C.command("seed 1729"); C.command("test nacht schnee stark"); C.run(19)
local edges=assert(A.runtime.edges,"missing outer renderer")
local map=assert(edges.minimap)
local tracker=assert(edges.tracker)
assert(map.frame:GetParent()==UIParent and tracker.frame:GetParent()==UIParent)
assert(map.frame.mouse==false and map.frame.wheel==false and map.frame.strata=="BACKGROUND")
assert(shown(map)>8 and shown(tracker)>8)
local above=false
for _,r in ipairs(tracker.frame.textures) do
    if r.shown and r.path:match("^OverBank") and r.y>tracker.geom.anchor:GetHeight()*.45 then above=true end
end
assert(above,"snow must project outside the header")
local state=A.runtime.sim
C.command("wetter klar"); C.command("zeit tag"); C.run(3)
assert(state.snow>.2 and state.wet>0 and shown(tracker)>0)
local n=#map.frame.textures
C.command("modul tracker aus"); assert(not tracker.frame:IsVisible())
C.command("modul tracker an"); assert(tracker.frame:IsVisible())
C.command("aus"); assert(not map.frame:IsVisible() and not tracker.frame:IsVisible())
C.command("an"); C.event("UI_SCALE_CHANGED"); assert(#map.frame.textures==n)
C.combat=true; C.event("PLAYER_REGEN_DISABLED"); assert(not map.frame:IsVisible() and not tracker.frame:IsVisible())
print("Außenkanten, Schneehöhe, Schmelze, Klickdurchlass und Aufräumen geprüft.")
