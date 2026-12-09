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
local function refresh() C.layout("UI_SCALE_CHANGED") end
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
assert(table.concat(C.messages," "):find("Minimap active %(Example%)"))
mode="unreadable"; refresh()
assert(not active("minimap") and not R.surfaces.minimap.active and active("tracker"))
mode="bound"; conflict=true; refresh()
assert(not active("minimap") and not R.surfaces.minimap.active and active("tracker"))
conflict=false; refresh()
assert(active("minimap"))
C.combat=true; C.event("PLAYER_REGEN_DISABLED"); assert(active("minimap"))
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
ring.w=133
local oval=assert(A.uiOuterEdge(ring,ring,"round"))
assert(oval.segments[1].r>=ring.w/2,"slight aspect rounding must still clear the widest extent")
assert(A.uiOuterEdge(panel,panel,"round")==nil)
print("Adapter routing, native recovery, inter-module occlusion, combat and circular clearance passed")

-- An undeployed adapter does no inspection work even on an explicit full scan.
local checks, calls, signals, stopped = 0, 0, 0, 0
local invalidate
C_AddOns = {IsAddOnLoaded = function()
    checks = checks + 1
    return false
end}
A.onUIAdapterChanged = function(keys)
    assert(keys.minimap and not keys.tracker)
    signals = signals + 1
end
A.registerUIAdapter({
    id="Scoped", addons={"ScopedUI","scopedui","ScopedCore"}, keys={"minimap"},
    subscribe=function(callback)
        invalidate = callback
        return function() stopped = stopped + 1 end
    end,
    inspect=function(key)
        assert(key=="minimap")
        calls = calls + 1
        return nil,true,panel
    end,
})
assert(checks==2 and A.inspectUI().minimap==nil and calls==0)
assert(not A.uiAddonLoaded("AnotherUI"))
local keys=A.uiAddonLoaded("scopedui")
assert(keys.minimap and not keys.tracker and not A.uiAddonLoaded("ScopedCore"))
local snapshot=A.inspectUI({tracker=true})
assert(not snapshot.minimap and calls==0)
assert(snapshot==A.inspectUI(keys,snapshot) and snapshot.minimap.provider=="Scoped" and calls==1)
invalidate("tracker")
assert(signals==0)
invalidate("minimap")
assert(signals==1)
A.unregisterUIAdapter("Scoped")
invalidate("minimap")
assert(signals==2 and stopped==1 and A.inspectUI().minimap==nil and calls==1)
assert(not A.uiAddonLoaded("ScopedUI"))

local priorNotify=A.onUIAdapterChanged
A.onUIAdapterChanged=nil
local present=false
C_AddOns.IsAddOnLoaded=function(name) return name=="LateUI" and present end
A.registerUIAdapter({id="Late",addons={"LateUI"},keys={"minimap"},inspect=function() return nil,true,panel end})
assert(not A.inspectUI({minimap=true}).minimap)
present=true
C.clock=C.clock+31
assert(A.inspectUI({minimap=true}).minimap.provider=="Late","recover a missing load notification")
A.unregisterUIAdapter("Late")
A.onUIAdapterChanged=priorNotify

local weak=setmetatable({}, {__mode="v"})
local function registerTemporary()
    local state={}
    weak[1]=state
    A.registerUIAdapter({
        id="Temporary", addons={"ScopedUI","ScopedCore"}, keys={"minimap"},
        inspect=function() return state.geometry end,
    })
end
local listener=A.onUIAdapterChanged
A.onUIAdapterChanged=nil
registerTemporary()
A.unregisterUIAdapter("Temporary")
A.onUIAdapterChanged=listener
collectgarbage()
assert(not weak[1], "the addon index must release removed providers")

-- A subscriber can unregister itself synchronously and still release its hook.
A.registerUIAdapter({
    id="SelfRemoving", keys={"minimap"},
    subscribe=function(callback)
        A.unregisterUIAdapter("SelfRemoving")
        callback("minimap")
        return function() stopped = stopped + 1 end
    end,
    inspect=function() error("unregistered inspector called") end,
})
assert(stopped==2 and signals==3 and A.inspectUI().minimap==nil)

local shared=A.uiOuterEdge(panel,panel,"rect")
local initialBlocks=#shared.blocks
local fail=false
A.onUIAdapterChanged=nil
A.registerUIAdapter({
    id="Persistent", keys={"minimap"},
    inspect=function()
        if fail then error("frame is temporarily unreadable") end
        return shared,true
    end,
})
snapshot=A.inspectUI({minimap=true})
local first=assert(A.resolveEdges("minimap",nil,nil,nil,snapshot))
assert(A.sameEdges(first,A.resolveEdges("minimap",nil,nil,nil,snapshot)))
assert(#shared.blocks==initialBlocks and not shared.groups and not shared.segments[1].len)
fail=true
A.inspectUI({minimap=true},snapshot)
assert(not snapshot.minimap.geometry and snapshot.minimap.obstacles[1]==panel)
fail=false
A.inspectUI({minimap=true},snapshot)
assert(A.sameEdges(first,A.resolveEdges("minimap",nil,nil,nil,snapshot)))

shared.disks={{x=0,y=50,r=10}}
snapshot=A.inspectUI({minimap=true})
local second=assert(A.resolveEdges("minimap",nil,nil,nil,snapshot))
assert(not A.sameEdges(first,second))
assert(A.edgeClear(first,0,50,0,1,1,1) and not A.edgeClear(second,0,50,0,1,1,1))
shared.segments[1].room=6
snapshot=A.inspectUI({minimap=true})
local third=assert(A.resolveEdges("minimap",nil,nil,nil,snapshot))
assert(not A.sameEdges(second,third))
local _,_,_,_,_,room=A.edgePoint(third,"top",.25,2)
assert(room==6)

print("Scoped discovery, subscriptions, provider error recovery, and cached geometry passed")

-- A discarded screen-bounds buffer must release each provider's widget even
-- when a subsequent obstacle made that key's entire read fail.
local weakBounds=setmetatable({},{__mode="v"})
local function transientBounds()
    local ordinary=C.native(nil,"Frame",990,-300,20,10)
    local partial=C.native(nil,"Frame",990,-340,20,10)
    local invalid=C.native(nil,"Frame",990,-380,20,10)
    invalid.GetRect=function() error("restricted bounds") end
    weakBounds[1],weakBounds[2]=ordinary,partial
    A.registerUIAdapter({id="TransientBounds",keys={"next","nextbar"},inspect=function(key)
        if key=="next" then return nil,true,ordinary end
        return nil,true,partial,{invalid}
    end})
    for i=1,2 do C.layout("UI_SCALE_CHANGED") end
    assert(R.blockerBounds.next and not R.blockerBounds.nextbar)
    A.unregisterUIAdapter("TransientBounds")
end
transientBounds()
for i=1,3 do C.layout("UI_SCALE_CHANGED") end
assert(not R.uiSnapshot.next and not R.uiSnapshot.nextbar)
collectgarbage("collect")
collectgarbage("collect")
assert(not weakBounds[1] and not weakBounds[2],"retired and partially read bounds retain removed widgets")
