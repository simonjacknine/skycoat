local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
SkycoatDB={effectSetupComplete=true,minimap=false,tracker=false,player=false,target=true,
    actionbar=false,xp=false,next=false,nextbar=false,wischen=true,calibration={snow={0,.5,1}}}
TargetFrame.visible=false
C.unitTargetExists=false
local timers={}
C_Timer={NewTimer=function(delay,callback)
    local timer={due=C.clock+delay,callback=callback,Cancel=function(self) self.cancelled=true end}
    timers[#timers+1]=timer
    return timer
end}
local A=C.load()
local driver
for _,f in ipairs(C.frames) do if f.events.PLAYER_LOGIN then driver=f end end
local updates,inspections,model,brush=0,0,0,0
local inspect,advance,poll=A.inspectUI,A.advance,A.pollBrush
A.inspectUI=function(...) inspections=inspections+1; return inspect(...) end
A.advance=function(...) model=model+1; return advance(...) end
A.pollBrush=function(...) brush=brush+1; return poll(...) end
local function frames(seconds)
    for i=1,seconds*60 do
        for index=#timers,1,-1 do
            local timer=timers[index]
            if timer.cancelled or timer.due<=C.clock then
                table.remove(timers,index)
                if not timer.cancelled then timer.callback() end
            end
        end
        if driver:GetScript("OnUpdate") then updates=updates+1 end
        C.advance(1/60)
    end
end
local function idleWindow()
    updates,inspections,model,brush=0,0,0,0
    local reads=C.reads
    for i=1,30 do
        C.event("UNIT_AURA","player")
        frames(1)
    end
    assert(updates==0 and inspections==0 and model==0 and brush==0 and reads==C.reads,
        ("30 s without target: %d updates, %d layout inspections, %d model calls, %d brush polls, %d weather polls")
        :format(updates,inspections,model,brush,C.reads-reads))
end
idleWindow()
local function target(exists)
    C.unitTargetExists=exists
    TargetFrame.visible=exists
    C.event("PLAYER_TARGET_CHANGED")
end
local edge=A.runtime.edges.target
assert(A.runtime.targetStandby and edge.frame and not edge.frame:IsShown())
C.weather={type=Enum.WeatherType.Snow,intensity=1}
C.event("WEATHER_CHANGED")
idleWindow()
target(true)
frames(1)
assert(edge.active and edge.frame:IsVisible() and edge.drawnState==A.runtime.real)
assert(A.runtime.real.kind=="snow" and A.runtime.real.fall>.5 and not A.liveWorkPending(),
    "the first target samples the current snow without replaying the entire idle interval")
target(false)
assert(not edge.frame:IsShown())
idleWindow()
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
idleWindow()
target(true)
assert(edge.geom.standby and edge.frame:IsVisible(),"first target in combat needs the cached safe ledge")
target(false)
assert(not edge.frame:IsShown())
idleWindow()
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
frames(1)
C.command("test day snow heavy")
idleWindow()
local resolve=A.resolveEdges
local targetBuilds=0
A.resolveEdges=function(key,host,art,arcs,ui,standby)
    if key=="target" and not standby then targetBuilds=targetBuilds+1 end
    return resolve(key,host,art,arcs,ui,standby)
end
C.command("module tracker on")
frames(4)
assert(A.runtime.edges.tracker.active and A.runtime.edges.tracker.frame:IsVisible())
assert(targetBuilds==0,"other visible modules must not rebuild the absent target")
A.resolveEdges=resolve
C.command("module tracker off")
idleWindow()

-- An adapter can claim the target while Skycoat sleeps. Retire the native
-- combat ledge promptly and remeasure it when the adapter releases its claim.
A.registerUIAdapter({id="ReservedTarget",keys={"target"},inspect=function() return nil,true end})
frames(1)
assert(not A.runtime.targetStandby and not driver:GetScript("OnUpdate"))
A.unregisterUIAdapter("ReservedTarget")
frames(1)
assert(A.runtime.targetStandby and not driver:GetScript("OnUpdate"))

-- A loading screen may change targets without a separate target-change event.
C.event("PLAYER_LEAVING_WORLD")
C.unitTargetExists=true
TargetFrame.visible=true
C.event("PLAYER_ENTERING_WORLD")
frames(1)
assert(edge.active and edge.frame:IsVisible())

-- Combat can mask unit presence. A private answer must leave a visible,
-- approved native standby available and must never be tested for truth.
target(false)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local private={}
local priorSecret=issecretvalue
issecretvalue=function(v) return v==private or priorSecret and priorSecret(v) end
UnitExists=function() return private end
TargetFrame.visible=true
C.event("PLAYER_TARGET_CHANGED")
assert(edge.active and edge.frame:IsVisible() and edge.geom.standby)
print("Target-only idle driver, weather continuity, combat wake-up, settings and adapter recovery verified.")
