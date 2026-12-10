local C=dofile("tests/client.lua")
local units=dofile("tests/unit_fixture.lua")(C)
dofile("tests/action_fixture.lua")(C)
local cpu,cost=0,0
GetTimePreciseSec=function() return cpu/1000 end
local A=C.load()
local R=A.runtime
C.command("icon off")
C.command("test 19:30 snow heavy")

local full,builds,peak,frameBuilds,byKey,inspected
local function reset()
    full,builds,peak,frameBuilds,byKey,inspected=0,0,0,0,{},{}
end
reset()
local inspect,resolve=A.inspectUI,A.resolveEdges
A.inspectUI=function(keys,...)
    if keys then
        for key in pairs(keys) do inspected[key]=(inspected[key] or 0)+1 end
    else
        full=full+1
    end
    return inspect(keys,...)
end
A.resolveEdges=function(key,host,art,arcs,ui,standby)
    assert(not C.combat,"geometry queried during combat")
    local label=standby and "standby" or key
    byKey[label]=(byKey[label] or 0)+1
    builds,frameBuilds=builds+1,frameBuilds+1
    cpu=cpu+cost
    return resolve(key,host,art,arcs,ui,standby)
end
local function step(dt)
    frameBuilds=0
    C.advance(dt)
    peak=math.max(peak,frameBuilds)
end
local function run(seconds)
    for i=1,math.ceil(seconds*120) do step(1/120) end
end

local failures={}
local function check(name,test)
    local ok,message=pcall(test)
    if not ok then failures[#failures+1]=name.." - "..message end
end

check("stable snow",function()
    local edge=R.edges.tracker
    for i=1,600 do
        local pass,scheduled=edge.pass,R.nextDraw
        step(1/120)
        if pass~=edge.pass then
            assert(C.clock+.000001>=scheduled,"unchanged fallback work triggered an extra paint before a render deadline")
        end
    end
    assert(full==0,"stable HUD triggered "..full.." full scans in five seconds")
    assert(peak<=2 and builds<85,"periodic geometry cost "..builds.." builds, peak "..peak)
    assert((byKey.tracker or 0)>=7,"lost the short tracker obstacle poll")
    assert(not inspected.minimap and not inspected.player,"prepared targets need no periodic legacy inspections")
    assert((byKey.standby or 0)<4,"rebuilding combat standby on unrelated polls")
end)

check("quest and unit events",function()
    C.command("test 19:30 snow heavy")
    reset()
    for i=1,8 do C.event("QUEST_LOG_UPDATE"); C.event("UNIT_AURA","party2") end
    run(.11)
    assert(byKey.tracker==1 and not byKey.actionbar and not byKey.player and not byKey.target and full==0,
        "a quest change must repair the tracker without rechecking distant HUD elements")
    for i=1,8 do C.event("UNIT_PORTRAIT_UPDATE","target") end
    run(.25)
    assert(byKey.target and not byKey.player and not byKey.actionbar and full==0,
        "target portrait events must stay local")
    reset()
    C.event("UNIT_AURA","player")
    C.event("CVAR_UPDATE","rotateMinimap")
    run(.11)
    assert(not inspected.player and not inspected.minimap and full==0,
        "player auras and map rotation must avoid legacy adapter scans")
end)

check("zone weather update",function()
    reset()
    local reads=C.reads
    C.event("ZONE_CHANGED_INDOORS")
    assert(C.reads>reads and full==0 and builds==0,"a new climate sample rebuilt the HUD")
end)

check("benchmark preview",function()
    local B=C.loadAddon("Skycoat_Benchmark")
    reset()
    B.start("snow",5,false)
    local previewScans=full
    B.stop()
    assert(previewScans==1,"benchmark preview bound the same scene "..previewScans.." times")
end)

check("measured layout budget",function()
    C.command("test 19:30 snow heavy")
    reset()
    cost=2
    C.event("UI_SCALE_CHANGED")
    for i=1,20 do step(1/120) end
    cost=0
    assert(peak<=1,"another geometry build started after a 2 ms build, peak "..peak)
    assert(not R.layoutBatch and byKey.standby and R.edges.target.active)
end)

check("silent obstacles",function()
    local tracker,target=R.surfaces.tracker,R.edges.target
    local moving=C.native(UIParent,"Button",100,950,30,30)
    A.registerUIAdapter({id="Floating control",keys={"nextbar"},inspect=function()
        return nil,true,moving
    end})
    C.command("module nextbar off")
    reset()
    moving.x,moving.y=478,768
    run(.8)
    assert(not A.edgeClear(target.geom,-62,28,0,1,3,2) and tracker.active,
        "an unannounced control on a disabled module must still clip the target")
    moving.x,moving.y=675,263
    run(.8)
    assert(A.edgeClear(target.geom,-62,28,0,1,3,2) and not tracker.active,
        "old and new neighbours both need a repair")
    moving.visible=false
    run(.8)
    assert(tracker.active,"a fully occluded native surface must recover")
    assert(full==0 and peak<=2,"adapter polling exceeded the incremental budget")
    A.unregisterUIAdapter("Floating control")
    local native=C.native(ObjectiveTrackerFrame.Header,"Texture",675,263,30,30)
    run(.8)
    assert(not tracker.active,"a new native decoration must reserve the tracker band")
    native.x,native.y=390,390
    run(.8)
    assert(tracker.active,"moving the native decoration must release the tracker band")
end)

check("global repairs after combat and Edit Mode",function()
    C.command("module nextbar on")
    C.combat=true
    C.event("PLAYER_REGEN_DISABLED")
    cost=2
    reset()
    C.combat=false
    C.event("PLAYER_REGEN_ENABLED")
    local eventBuilds=builds
    run(.24)
    local afterCombat=peak
    reset()
    C.event("EDIT_MODE_LAYOUTS_UPDATED")
    run(.24)
    cost=0
    assert(eventBuilds<=1 and afterCombat<=1,"combat release rebuilt the entire HUD")
    assert(peak<=1 and not R.layoutBatch,"Edit Mode release exceeded the geometry budget")
    assert(not R.edges.actionbar.active and R.edges.target.active and R.surfaces.tracker.active)
end)

check("native unit hide, show and drag",function()
    C.command("test 19:30 snow heavy")
    reset()
    TargetFrame.visible=false
    run(.15)
    assert(not R.edges.target.active)
    TargetFrame.visible=true
    run(.35)
    assert(R.edges.target.active,"a briefly hidden unit frame waited for the slow fallback")
    units.move("target",785,702)
    run(.35)
    assert(R.edges.target.geom.screenX==785 and R.edges.target.geom.screenY==702,
        "an unreported move left the old collision geometry")
end)

check("signal with unreadable obstacle bounds",function()
    local obstacle=C.native(UIParent,"Frame",100,950,30,30)
    obstacle.GetRect=function() error("restricted rectangle") end
    local signal
    A.registerUIAdapter({id="Private control",keys={"player"},inspect=function() return nil,true,obstacle end,
        subscribe=function(notify) signal=notify end})
    C.command("test 19:30 snow heavy")
    reset()
    signal("player")
    run(.24)
    assert(not byKey.actionbar and byKey.target and byKey.tracker and byKey.standby and peak<=2,
        "unknowable bounds require bounded revalidation of neighbours after a signal")
    A.unregisterUIAdapter("Private control")
end)

check("fallback while an adapter is signalling",function()
    local signal
    A.registerUIAdapter({id="Moving window",keys={"nextbar"},inspect=function() end,
        subscribe=function(notify) signal=notify end})
    C.command("test 19:30 snow heavy")
    local icon=C.native(ObjectiveTrackerFrame.Header,"Texture",675,263,30,30)
    cost=2
    reset()
    for i=1,60 do signal("nextbar"); step(1/60) end
    cost=0
    local clipped=not R.surfaces.tracker.active
    assert(inspected.nextbar and inspected.nextbar>1,"the signalling provider must share the work queue")
    icon.visible=false
    A.unregisterUIAdapter("Moving window")
    assert(clipped and peak<=1,"adapter events starved the tracker fallback")
end)

check("first appearance of a hidden stock frame",function()
    local fresh=dofile("tests/client.lua")
    dofile("tests/unit_fixture.lua")(fresh)
    TargetFrame.visible=false
    local addon=fresh.load()
    fresh.run(.25)
    TargetFrame.visible=true
    fresh.run(.25)
    assert(addon.runtime.edges.target.active,"a newly visible stock frame waited for its slow poll")
end)

check("first provider after hidden login",function()
    local fresh=dofile("tests/client.lua")
    SkycoatDB={effectSetupComplete=true,minimap=false,tracker=false,player=false,target=false,
        actionbar=false,xp=false,next=true,nextbar=true}
    local addon=fresh.load()
    local frame=fresh.native(UIParent,"Frame",750,900,170,50)
    local control=fresh.native(UIParent,"Button",740,927,16,16)
    addon.registerUIAdapter({id="Disabled unit control",keys={"player"},inspect=function()
        return nil,true,control
    end})
    addon.registerUIAdapter({id="Late window",keys={"next"},addons={"QuestTargets"},inspect=function()
        return addon.uiOuterEdge(frame,frame,"rect"),true
    end})
    fresh.event("ADDON_LOADED","QuestTargets")
    fresh.run(.5)
    local snapshot=assert(addon.runtime.uiSnapshot)
    local edge=addon.runtime.edges.next
    assert(snapshot.player.obstacles[1]==control and snapshot.next.provider=="Late window" and edge.active,
        "the first visible provider needs a snapshot including disabled owners")
    assert(not addon.edgeClear(edge.geom,-10,27,0,1,1,1) and addon.edgeClear(edge.geom,30,27,0,1,1,1),
        "reserve the overlapping control and retain the clear part of the window rim")
end)
assert(#failures==0,table.concat(failures,"\n"))
print("Scoped layout events, bounded fallback, stable paint cadence and silent obstacle movement passed.")
