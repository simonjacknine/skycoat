local C=dofile("tests/client.lua")
local A=C.load()
local R=A.runtime
local panel=C.native(UIParent,"Frame",485,520,170,90)
local neighbour=C.native(UIParent,"Frame",560,564,25,25)
local body=C.native(UIParent,"Frame",405,559,22,22)
local flyout=C.native(UIParent,"Frame",450,473,18,18)
local trackerBare=false
local mode="free"
A.registerUIAdapter("Example",function(key)
    if mode=="free" then return end
    if key=="minimap" then
        if mode=="unreadable" then error("protected coordinates") end
        return A.uiOuterEdge(panel,panel,"rect"),true
    end
    if key=="tracker" then
        if trackerBare then return nil,true,body end
        local g=A.uiOuterEdge(body,neighbour,"rect")
        g.obstacles={flyout,panel}
        return g,true
    end
end)
local conflict=false
A.registerUIAdapter("Other",function(key)
    if conflict and key=="minimap" then return A.uiOuterEdge(panel,panel,"rect"),true end
end)
local function refresh() C.event("UI_SCALE_CHANGED") end
local function active(key) return R.edges[key].active end
local function nativeMap() return R.surfaces.minimap.active and not R.edges.minimap.geom.provider end

assert(nativeMap())
mode="bound"; refresh()
assert(active("minimap") and R.edges.minimap.geom.anchor==panel and not R.surfaces.minimap.active)
assert(R.edges.tracker.geom.provider=="Example" and not R.surfaces.tracker.active)
assert(A.edgeClear(R.edges.minimap.geom,0,45,0,1,1,.5),"a shared anchor cannot block its own rim")
assert(not A.edgeClear(R.edges.minimap.geom,75,47,0,1,1,1),"sibling panel blocks the exposed rim")
assert(not A.edgeClear(R.edges.minimap.geom,-80,45,0,1,1,1),"owner can extend beyond decoration")
assert(not A.edgeClear(R.edges.minimap.geom,-35,-48,0,1,1,1),"a sibling's attached panel is occupied")
trackerBare=true; refresh()
assert(not active("tracker") and not A.edgeClear(R.edges.minimap.geom,-80,45,0,1,1,1))
trackerBare=false; refresh()
C.command("modul tracker aus")
assert(not active("tracker") and not A.edgeClear(R.edges.minimap.geom,75,47,0,1,1,1))
C.command("modul tracker an")
C.command("status")
assert(table.concat(C.messages," "):find("Minimap aktiv %(Example%)"))
mode="unreadable"; refresh()
assert(not active("minimap") and not R.surfaces.minimap.active and active("tracker"))
mode="bound"; conflict=true; refresh()
assert(not active("minimap") and not R.surfaces.minimap.active and active("tracker"))
conflict=false; refresh()
assert(active("minimap"))
C.combat=true; C.event("PLAYER_REGEN_DISABLED"); assert(not active("minimap"))
C.combat=false; C.event("PLAYER_REGEN_ENABLED"); assert(active("minimap"))
mode="free"; refresh()
assert(nativeMap() and R.surfaces.tracker.active)
local floating=C.native(UIParent,"Frame",299,334,30,30)
A.registerUIAdapter("FloatingUnit",function(key)
    if key=="player" then return nil,true,floating end
end)
refresh()
assert(R.surfaces.minimap.active and R.surfaces.minimap.openArcs<15,"mixed UI must also clip native paint")
floating.x,floating.y=675,263
refresh()
assert(not R.surfaces.tracker.active and R.surfaces.minimap.openArcs==15)
floating.visible=false
refresh()
assert(R.surfaces.tracker.active)
local ring=C.native(UIParent,"Frame",490,500,130,130)
local g=A.uiOuterEdge(ring,ring,"round")
assert(not A.edgeClear(g,0,57,0,1,15,2))
assert(A.edgeClear(g,0,67,0,1,15,2))
assert(A.uiOuterEdge(panel,panel,"round")==nil)
print("Adapter routing, native recovery, inter-module occlusion, combat and circular clearance passed")
