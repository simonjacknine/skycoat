local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local A=C.load()
local R=A.runtime
local panel=C.native(UIParent,"Frame",485,520,170,90)
local neighbour=C.native(UIParent,"Frame",560,564,25,25)
local body=C.native(UIParent,"Frame",405,559,22,22)
local flyout=C.native(UIParent,"Frame",450,473,18,18)
local targetBare=false
local mode="free"
A.registerUIAdapter("Example",function(key)
    if mode=="free" then return end
    if key=="tracker" then
        if mode=="unreadable" then error("protected coordinates") end
        return A.uiOuterEdge(panel,panel,"rect"),true
    end
    if key=="target" then
        if targetBare then return nil,true,body end
        local g=A.uiOuterEdge(body,neighbour,"rect")
        g.obstacles={flyout,panel}
        return g,true
    end
end)
local conflict=false
A.registerUIAdapter("Other",function(key)
    if conflict and key=="tracker" then return A.uiOuterEdge(panel,panel,"rect"),true end
end)
local function refresh() C.layout("UI_SCALE_CHANGED") end
local function active(key) return R.edges[key].active end
local function nativeTracker() return R.surfaces.tracker.active and not R.edges.tracker.geom.provider end

assert(nativeTracker())
mode="bound"; refresh()
assert(active("tracker") and R.edges.tracker.geom.anchor==panel and not R.surfaces.tracker.active)
assert(R.edges.target.geom.provider=="Example")
assert(A.edgeClear(R.edges.tracker.geom,0,45,0,1,1,.5),"a shared anchor cannot block its own rim")
assert(not A.edgeClear(R.edges.tracker.geom,75,47,0,1,1,1),"sibling panel blocks the exposed rim")
assert(not A.edgeClear(R.edges.tracker.geom,-80,45,0,1,1,1),"owner can extend beyond decoration")
assert(not A.edgeClear(R.edges.tracker.geom,-35,-48,0,1,1,1),"a sibling's attached panel is occupied")
targetBare=true; refresh()
assert(not active("target") and not A.edgeClear(R.edges.tracker.geom,-80,45,0,1,1,1))
targetBare=false; refresh()
C.command("modul target aus")
assert(not active("target") and not A.edgeClear(R.edges.tracker.geom,75,47,0,1,1,1))
C.command("modul target an")
C.command("status")
assert(table.concat(C.messages," "):find("Quest Tracker active %(Example%)"))
mode="unreadable"; refresh()
assert(not active("tracker") and not R.surfaces.tracker.active and active("target"))
mode="bound"; conflict=true; refresh()
assert(not active("tracker") and not R.surfaces.tracker.active and active("target"))
conflict=false; refresh()
assert(active("tracker"))
C.combat=true; C.event("PLAYER_REGEN_DISABLED"); assert(active("tracker"))
C.combat=false; C.event("PLAYER_REGEN_ENABLED"); assert(active("tracker"))
mode="free"; refresh()
assert(nativeTracker() and active("target") and not R.edges.target.geom.provider)
local floating=C.native(UIParent,"Frame",478,768,30,30)
local signal
A.registerUIAdapter({id="FloatingUnit",keys={"player"},
    inspect=function() return nil,true,floating end,
    subscribe=function(notify) signal=notify end})
refresh()
assert(R.surfaces.tracker.active and not A.edgeClear(R.edges.target.geom,-62,28,0,1,3,2),
    "a migrated module can still publish obstacles for its native neighbours")
floating.x,floating.y=675,263
signal("player"); C.run(.25,60)
assert(not R.surfaces.tracker.active and A.edgeClear(R.edges.target.geom,-62,28,0,1,3,2))
floating.visible=false
signal("player"); C.run(.25,60)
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
    assert(keys.target and not keys.tracker)
    signals = signals + 1
end
A.registerUIAdapter({
    id="Scoped", addons={"ScopedUI","scopedui","ScopedCore"}, keys={"target"},
    subscribe=function(callback)
        invalidate = callback
        return function() stopped = stopped + 1 end
    end,
    inspect=function(key)
        assert(key=="target")
        calls = calls + 1
        return nil,true,panel
    end,
})
assert(checks==2 and A.inspectUI().target==nil and calls==0)
assert(not A.uiAddonLoaded("AnotherUI"))
local keys=A.uiAddonLoaded("scopedui")
assert(keys.target and not keys.tracker and not A.uiAddonLoaded("ScopedCore"))
local snapshot=A.inspectUI({tracker=true})
assert(not snapshot.target and calls==0)
assert(snapshot==A.inspectUI(keys,snapshot) and snapshot.target.provider=="Scoped" and calls==1)
invalidate("tracker")
assert(signals==0)
invalidate("target")
assert(signals==1)
A.unregisterUIAdapter("Scoped")
invalidate("target")
assert(signals==2 and stopped==1 and A.inspectUI().target==nil and calls==1)
assert(not A.uiAddonLoaded("ScopedUI"))

local priorNotify=A.onUIAdapterChanged
A.onUIAdapterChanged=nil
local present=false
C_AddOns.IsAddOnLoaded=function(name) return name=="LateUI" and present end
A.registerUIAdapter({id="Late",addons={"LateUI"},keys={"target"},inspect=function() return nil,true,panel end})
assert(not A.inspectUI({target=true}).target)
present=true
C.clock=C.clock+31
assert(A.inspectUI({target=true}).target.provider=="Late","recover a missing load notification")
A.unregisterUIAdapter("Late")
A.onUIAdapterChanged=priorNotify

local weak=setmetatable({}, {__mode="v"})
local function registerTemporary()
    local state={}
    weak[1]=state
    A.registerUIAdapter({
        id="Temporary", addons={"ScopedUI","ScopedCore"}, keys={"target"},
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
    id="SelfRemoving", keys={"target"},
    subscribe=function(callback)
        A.unregisterUIAdapter("SelfRemoving")
        callback("target")
        return function() stopped = stopped + 1 end
    end,
    inspect=function() error("unregistered inspector called") end,
})
assert(stopped==2 and signals==3 and A.inspectUI().target==nil)

local shared=A.uiOuterEdge(panel,panel,"rect")
local initialBlocks=#shared.blocks
local fail=false
A.onUIAdapterChanged=nil
A.registerUIAdapter({
    id="Persistent", keys={"target"},
    inspect=function()
        if fail then error("frame is temporarily unreadable") end
        return shared,true
    end,
})
snapshot=A.inspectUI({target=true})
local first=assert(A.resolveEdges("target",nil,nil,nil,snapshot))
assert(A.sameEdges(first,A.resolveEdges("target",nil,nil,nil,snapshot)))
assert(#shared.blocks==initialBlocks and not shared.groups and not shared.segments[1].len)
fail=true
A.inspectUI({target=true},snapshot)
assert(not snapshot.target.geometry and snapshot.target.obstacles[1]==panel)
fail=false
A.inspectUI({target=true},snapshot)
assert(A.sameEdges(first,A.resolveEdges("target",nil,nil,nil,snapshot)))

shared.disks={{x=0,y=50,r=10}}
snapshot=A.inspectUI({target=true})
local second=assert(A.resolveEdges("target",nil,nil,nil,snapshot))
assert(not A.sameEdges(first,second))
assert(A.edgeClear(first,0,50,0,1,1,1) and not A.edgeClear(second,0,50,0,1,1,1))
shared.segments[1].room=6
snapshot=A.inspectUI({target=true})
local third=assert(A.resolveEdges("target",nil,nil,nil,snapshot))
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
