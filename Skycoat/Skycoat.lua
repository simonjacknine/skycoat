local addonName, A = ...
local driver=CreateFrame("Frame")
local R={mode="live", live={}, outOfWorld=true, clockBase=0, manual={minute=1170,kind="rain",level=2},
    events=0, nextDraw=0, nextRead=0, play=0, modelPlay=0, scenePlay=0, ticks=0, nonce=0}
A.runtime=R
local db,ready,weatherEvent
local function say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffdfb780Skycoat|r  "..msg) end
local function newSeed()
    R.nonce=R.nonce+1
    local stamp=type(GetServerTime)=="function" and GetServerTime() or 8159
    return A.hash(stamp,math.floor(GetTime()*100)+R.nonce)
end

-- Queue each interval with its original inputs when its steps exceed the frame budget.
local first,last,freeEntry
function A.liveWorkPending() return first~=nil and SkycoatDB.simulationSpeed~=0 end

local function frameMilliseconds()
    if debugprofilestop then return debugprofilestop() end
    if GetTimePreciseSec then return GetTimePreciseSec()*1000 end
    return GetTime()*1000
end
local frameAt,frameStart,frameLimit,modelSteps
local function beginBudget(now)
    if frameAt==now then
        if R.combat then frameLimit=.8 end
        return
    end
    local locked=R.combat
    frameAt,frameStart,frameLimit,modelSteps=now,frameMilliseconds(),locked and .8 or 1.5,0
end
local function timeLeft()
    local elapsed=frameMilliseconds()-frameStart
    return elapsed>=0 and elapsed<frameLimit-.000001
end
local function modelTimeLeft()
    -- GetTime alone can stand still throughout a rendered frame. Bound that
    -- fallback and a stalled precise clock while keeping every pending slice.
    return modelSteps<((debugprofilestop or GetTimePreciseSec) and 80 or 2) and timeLeft()
end
local function integrate(input,dt)
    A.advanceWeather(R.real,input.minute,input.kind,input.level,1,dt,input.day,input.thermal or "unlocated",input.ambient,input.power)
end
local function drainPending(now)
    if not A.liveWorkPending() then return end
    beginBudget(now)
    while first and modelTimeLeft() do
        local entry=first
        integrate(entry,entry.dt)
        modelSteps=modelSteps+1
        entry.steps=entry.steps-1
        if entry.steps==0 then
            first=entry.next
            if not first then last=nil end
            entry.next,freeEntry=freeEntry,entry
        end
    end
end
local function queueLive(input,steps,dt)
    local entry=freeEntry
    if entry then freeEntry=entry.next else entry={profile={}} end
    entry.next=nil
    entry.steps,entry.dt,entry.kind,entry.level,entry.power=steps,dt,input.kind,input.level,input.power
    entry.minute,entry.day,entry.thermal=input.minute,input.day,input.thermal
    local ambient=input.ambient
    if ambient then
        entry.profile.humidity,entry.profile.sand=ambient.humidity,ambient.sand
        entry.profile.fog,entry.profile.indoorFog=ambient.fog,ambient.indoorFog
    end
    entry.ambient=ambient and entry.profile or nil
    if last then last.next=entry else first=entry end
    last=entry
end
-- World entry publishes the weather immediately. Keep both live clocks
-- unstarted until the login/reload screen is gone, even across weather events.
-- nil = no visibility signal yet, true = loading, false = ready.
local loadingScreen,firstFrameEvent
local function startLiveClocks(now)
    if R.realAt or R.outOfWorld or loadingScreen then return end
    R.realAt,R.clockAt=now,now
    return true
end
local function liveClock(now)
    if not R.realAt then return 0 end
    return R.clockBase+(now-R.clockAt)*R.effectRate
end
function A.effectClock(now)
    if R.mode=="live" then return liveClock(now) end
    if R.previewAsleep then return R.play end
    return R.play+math.max(0,now-R.playAt)*R.effectRate
end

local lastLoopCycle,lastModelCycle
local function loopPosition(clock)
    local cycle=math.floor((clock+.000001)/A.period.loop)
    return math.max(0,clock-cycle*A.period.loop),cycle
end
local function paletteClock(now)
    local clock=A.effectClock(now)
    if R.mode=="loop" then return loopPosition(clock) end
    return clock
end

local function runLiveSteps(now,steps,dt,source)
    source=source or R.live
    beginBudget(now)
    while steps>0 and not first and modelTimeLeft() do
        integrate(source,dt)
        modelSteps=modelSteps+1
        steps=steps-1
    end
    if steps>0 then
        queueLive(source,steps,dt)
    end
end

-- Count hundredths of the ordinary live steps. Carry their actual duration
-- too, since paints, weather events and reduced motion can have different spacing.
local liveCredit,liveRemainder=0,0
local function flushLiveRemainder(now)
    if liveRemainder>0 then runLiveSteps(now,1,liveRemainder) end
    liveCredit,liveRemainder=0,0
end
local function advanceReal(now,source)
    if not R.realAt then return end
    local elapsed=now-R.realAt
    R.realAt=now
    if first then drainPending(now) end
    if not R.live.kind or elapsed<=0 then return end
    -- Preview overrides belong to the demonstration. Live character weather
    -- keeps its account clock while the optional benchmark owns the display.
    local speed=SkycoatDB.simulationSpeed
    if speed==0 then return end
    local steps=R.paused and 1 or math.min(80,math.ceil(elapsed/.4))
    local dt=elapsed/steps
    if speed==100 then return runLiveSteps(now,steps,dt,source) end
    local duration=liveRemainder+elapsed*speed/100
    if R.paused then
        -- Only the state on the next wake-up will be visible.
        liveCredit,liveRemainder=0,0
        runLiveSteps(now,1,duration,source)
    else
        local credit=liveCredit+steps*speed
        local due=math.floor(credit/100)
        liveCredit=credit%100
        if due>0 then
            liveRemainder=dt*liveCredit/100
            due=math.min(80,due)
            runLiveSteps(now,due,(duration-liveRemainder)/due)
        else
            liveRemainder=duration
        end
    end
end

local function readClimate(now,canContinue,wake,changed)
    local l=R.live
    local thermal,place,source,ambient,pending=A.readZoneClimate(canContinue,l.indoors)
    if wake or R.wakePending then
        -- Wait for the budgeted location lookup before aging a whole gap.
        -- A normal live step can reuse the previous climate during lookup.
        changed=changed or R.wakeChanged
        if pending then
            R.climatePending,R.wakePending,R.wakeChanged=true,true,changed
            return
        end
        wake=true
        R.wakePending,R.wakeChanged=nil,nil
    end
    if pending then
        -- Do not heat a freezing surface while the local names are loading.
        thermal,ambient=l.thermal,l.ambient
    else
        l.zoneThermal,l.zoneAmbient=thermal,ambient
        l.place,l.climateSource=place,source
        if l.indoors and source~="shelter" then thermal=math.max(20,thermal or 0) end
    end
    if l.indoors and not (ambient and ambient.indoorFog) then ambient=nil end
    if wake then
        -- No event timestamp for this gap. Age deposits in the observed
        -- climate without replaying either precipitation across a missed change.
        if changed or thermal~=l.thermal or ambient~=l.ambient then
            -- A nil level supplies no precipitation. Retain the observed
            -- kind so intensity-only changes cannot rotate the episode seed.
            advanceReal(now,{kind=l.kind,minute=l.minute,day=l.day,thermal=thermal})
        else
            advanceReal(now)
        end
    end
    local indoorChange=l.indoors and thermal~=l.thermal
    if thermal~=l.thermal or ambient~=l.ambient then
        advanceReal(now)
        flushLiveRemainder(now)
        l.thermal,l.ambient=thermal,ambient
    end
    R.climatePending=pending
    -- A pass and an inn share the same weather kind. Publish the thaw state
    -- before the next paint, even if no material time elapsed at the boundary.
    if (SkycoatDB.simulationSpeed>0 or not R.real.kind) and (indoorChange or (last or R.real).kind~=l.kind) then
        if last then queueLive(l,1,0) else integrate(l,0) end
    end
end
local function readLive(now,canContinue,timestamped)
    beginBudget(now)
    local wake=R.wakePending or R.paused and not timestamped and R.realAt and now>R.realAt
    if wake then flushLiveRemainder(now) else advanceReal(now) end
    local l=R.live
    local minute,day=A.readTime()
    local kind,level,id,raw,source=A.readWeather(db.calibration)
    l.clientKind,l.clientLevel,l.source=kind,level,source
    local power=source=="native" and raw or source and A.levelPower(level) or 0
    l.indoors=A.readIndoors(l.indoors)
    if l.indoors then kind,level,power="indoors",nil,0 end
    local changed=kind~=l.kind or level~=l.level or power~=l.power
    if changed or minute~=l.minute or day~=l.day then flushLiveRemainder(now) end
    l.minute,l.day=minute,day
    l.kind,l.level,l.id,l.raw,l.power=kind,level,id,raw,power
    readClimate(now,canContinue or timeLeft,wake,changed)
    R.nextRead=now+4
end

local function syncReal(now)
    if R.paused and now~=R.realAt then readLive(now) else advanceReal(now) end
end

local function sceneAt(t)
    if R.mode=="demo" then return A.demoScene(t,R.sim.seed) end
    if R.mode=="schmelze" then return A.thawScene(t) end
    if R.mode=="schmiede" then return A.forgeScene(t) end
    if R.mode=="klimawechsel" then return A.ambientScene(t) end
    if R.mode=="sandsturm" then return A.sandScene(t) end
    if R.mode=="material" then return A.materialScene(t) end
    if R.mode=="lang" then return A.longScene(t) end
    if R.mode=="kanten" then return A.contourScene(t) end
    if R.mode=="loop" then return A.loopScene(t) end
    local src=R.mode=="live" and R.live or R.manual
    return src.minute,src.kind,src.level,1,src.day,src.thermal,src.place,src.ambient
end

local function presentationTime(now)
    if R.mode~="demo" then return R.modelPlay end
    if R.previewAsleep then return R.scenePlay end
    return R.scenePlay+math.max(0,now-R.playAt)
end

local function sampleLoop(state,t,dt)
    local minute,kind,level,rain=A.loopScene(t)
    A.advanceWeather(state,minute,kind,level,rain,dt)
    state.rain,state.wind,state.mist,state.wet=A.loopRainPose(t,rain)
    -- This five-second recording has a fixed 62% peak and no warm-up.
    -- Ease the breeze over the same phase on the first and last frame.
    state.airWind=A.levelPower(1)*A.smooth((state.rain-.5)/(A.levelPower(2)-.5))
    state.windX=state.wind*state.windBearing
end

local simulationSpeeds={demo=3,schmelze=3,lang=1.5}
local function simulation(now)
    if R.mode=="live" then advanceReal(now); return R.real end
    local elapsed=math.max(0,now-R.playAt)
    R.playAt=now
    local playElapsed=elapsed
    -- Loading screens or a sleeping client can return minutes in a single frame.
    -- The analytic loop is seekable. Other demos resume at the suspended tick.
    if elapsed>2 and R.mode~="loop" then elapsed=0 end
    local previousModel=R.modelPlay
    R.scenePlay=R.scenePlay+(R.mode=="demo" and playElapsed or elapsed)
    R.play=R.play+playElapsed*R.effectRate
    local rate=R.mode=="test" and R.manual.simulationRate or R.simulationRate
    R.modelPlay=R.modelPlay+elapsed*rate
    local finish=math.floor(R.modelPlay*20+.000001)
    if R.mode=="loop" then
        if finish~=R.ticks then sampleLoop(R.sim,finish/20,(finish-R.ticks)/20) end
        R.ticks=finish
        return R.sim
    end
    -- Sample scripted weather at a fixed 20 Hz in simulation time.
    local sceneSpeed=simulationSpeeds[R.mode] or 1
    local dt=sceneSpeed/20
    for i=R.ticks+1,finish do
        local sample=(i-.5)/20
        if R.mode=="demo" then sample=R.scenePlay-elapsed+(sample-previousModel)/rate end
        local minute,kind,level,gain,day,thermal,_,ambient=sceneAt(sample)
        A.advanceWeather(R.sim,minute,kind,level,gain,dt,day,thermal,ambient)
    end
    R.ticks=finish
    return R.sim
end

local function suspendPreview(now)
    if R.mode~="live" and not R.previewAsleep then
        simulation(now)
        R.previewAsleep=true
    end
    R.playAt=now
end

local profiles = A.profileRenderer
local profileDirty={}
local refresh,requestOptions,openRequestedPanel,update
local sleepTimer
local function stopDriver()
    if sleepTimer then sleepTimer:Cancel(); sleepTimer=nil end
    if driver:GetScript("OnUpdate") then driver:SetScript("OnUpdate",nil) end
end
local function wakeDriver()
    if R.outOfWorld then return end
    if sleepTimer then sleepTimer:Cancel(); sleepTimer=nil end
    if driver:GetScript("OnUpdate")~=update then driver:SetScript("OnUpdate",update) end
end
local function enabled(key)
    return db.enabled and A.weatherTargets[key] and db[A.moduleSettingKey(key)]~=false and A.hasWeatherProfile(key)
end
local function invalidateProfiles()
    for key in pairs(A.weatherTargets) do
        if enabled(key) then profileDirty[key]=true end
    end
end
local function clearProfiles()
    profiles:clear()
    for key in pairs(profileDirty) do profileDirty[key]=nil end
end
local function layoutLocked()
    return R.combat or (InCombatLockdown and InCombatLockdown()) or R.editing
        or (EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive())
end
local bindAt,bindCount
local function syncBindings(now)
    if not next(profileDirty) or layoutLocked() then return false end
    if bindAt~=now then bindAt,bindCount=now,0 end
    beginBudget(now)
    local changed=false
    -- Wake live weather on the player first. Optional targets change Lua's
    -- table order and can otherwise put a dozen hidden windows ahead of it.
    local key=profileDirty.player and "player" or next(profileDirty)
    while key and bindCount<3 and (bindCount==0 or timeLeft()) do
        bindCount=bindCount+1
        profileDirty[key]=nil
        if profiles:bind(key,enabled(key)) then changed=true end
        key=next(profileDirty)
    end
    return changed
end
local function paint(now,force)
    if R.outOfWorld then return end
    if not db.enabled then clearProfiles() end
    local changed=syncBindings(now)
    if not profiles:hasSubscribers() then
        suspendPreview(now)
        R.paused=true
        return
    end
    if R.previewAsleep then R.playAt=now; R.previewAsleep=nil end
    if R.paused and not R.wakePending and now~=R.realAt then readLive(now,timeLeft) end
    if R.wakePending then return end
    local rate=db.reduced and 0 or R.effectRate
    local sample=force or changed or R.paused or now+.000001>=R.nextDraw
    R.paused=false
    if not sample and now+.000001<profiles.nextDue then return end
    local state=R.mode=="live" and R.real or R.sim
    local modelRestart=false
    if sample then
        state=simulation(now)
        -- Material time and playback deadlines are independent.
        local modelRate=R.mode=="test" and R.manual.simulationRate or R.simulationRate
        R.nextDraw=modelRate==0 and math.huge or now+(R.mode=="live" and .1 or .05)
        if R.mode=="loop" and modelRate>0 then
            local phase,cycle=loopPosition(R.modelPlay)
            R.nextDraw=math.min(R.nextDraw,now+(A.period.loop-phase)/modelRate)
            modelRestart=cycle~=lastModelCycle
            lastModelCycle=cycle
        end
    end
    local clock,cycle=paletteClock(now)
    profiles:update(state,now,clock,sample,rate,modelRestart or cycle and cycle~=lastLoopCycle)
    lastLoopCycle=cycle
    if cycle and rate>0 and profiles.nextDue<math.huge then
        -- A capture boundary can fall between both the model and strip deadlines.
        R.nextDraw=math.min(R.nextDraw,now+(A.period.loop-clock)/rate)
    end
end
local function timerWake()
    sleepTimer=nil
    wakeDriver()
end
local function driverTimer()
    if A.measureBenchmarkRoot then A.measureBenchmarkRoot("Driver timer",timerWake) else timerWake() end
end
local function schedule(now)
    if R.outOfWorld then stopDriver(); return end
    if not R.realAt then
        if loadingScreen or firstFrameEvent then stopDriver() else wakeDriver() end
        return
    end
    if R.climatePending or A.liveWorkPending() or next(profileDirty) and not layoutLocked() then
        wakeDriver()
        return
    end
    if R.paused then stopDriver(); return end
    local delay=math.min(R.nextDraw,profiles.nextDue,R.nextRead)-now
    if delay>=.024 and C_Timer and C_Timer.NewTimer then
        stopDriver()
        sleepTimer=C_Timer.NewTimer(math.max(.001,delay-.006),driverTimer)
    else wakeDriver() end
end
local function onUpdate()
    local now=GetTime()
    -- OnUpdate can run behind the login screen. Use it only as a fallback
    -- on clients that cannot report their first rendered frame.
    if not R.realAt and not firstFrameEvent then startLiveClocks(now) end
    if R.layoutPending and not layoutLocked() then
        R.layoutPending=nil
        A.updateMinimapButton(SkycoatDB,requestOptions)
        openRequestedPanel()
    end
    if first or R.climatePending then
        beginBudget(now)
        drainPending(now)
        if R.climatePending and timeLeft() then readClimate(now,timeLeft) end
    end
    if not R.paused and now>=R.nextRead then readLive(now,timeLeft) end
    paint(now,false)
    schedule(now)
end
update=onUpdate

local benchmark
local function wrapDriver(profiler,detail)
    local event=driver:GetScript("OnEvent")
    local function measuredEvent(...)
        return A.measureBenchmarkRoot("OnEvent",event,...)
    end
    local function measuredUpdate(...)
        return A.measureBenchmarkRoot("OnUpdate",onUpdate,...)
    end
    driver:SetScript("OnEvent",measuredEvent)
    update=measuredUpdate
    if driver:GetScript("OnUpdate")==onUpdate then driver:SetScript("OnUpdate",update) end
    local originalPaint=paint
    if detail then
        paint=profiler:wrap("Paint (all entry points)",paint)
    end
    return function()
        paint=originalPaint
        update=onUpdate
        if driver:GetScript("OnUpdate")==measuredUpdate then driver:SetScript("OnUpdate",update) end
        if driver:GetScript("OnEvent")==measuredEvent then driver:SetScript("OnEvent",event) end
    end
end

local function benchmarkContext()
    local state=R.mode=="live" and R.real or R.sim
    local _,kind,level=sceneAt(presentationTime(GetTime()))
    return ("%s/%s/%s · seed %s · effect %s · %s motion · prepared palettes · Skycoat %s")
        :format(R.mode,kind or "unknown",level or "-",state.seed or "-",db.effekt,
            db.reduced and "reduced" or "normal",db.enabled and "on" or "off")
        .." · speed "..db.effectSpeed.."% · simulation "..db.simulationSpeed.."%"
end
function A.deferLayoutRefresh()
    invalidateProfiles()
    R.layoutPending=true
    wakeDriver()
end
refresh=function()
    if R.outOfWorld then return end
    local now=GetTime()
    paint(now,true)
    schedule(now)
end

-- User edits belong to the scene that will still be active after the test.
-- A current-scene measurement leaves this hook unset so transitions are measurable.
local function interruptBenchmarkPreview()
    if A.interruptBenchmarkPreview then A.interruptBenchmarkPreview() end
end

-- Settle both clocks at the old rates. Callers refresh after all edits.
local function setSpeed(kind,percent)
    if percent==(kind=="simulation" and db.simulationSpeed or db.effectSpeed) then return false end
    local now=GetTime()
    syncReal(now)
    if kind=="simulation" then flushLiveRemainder(now) end
    if R.mode~="live" and not R.paused then simulation(now) end
    R.playAt=now
    if kind=="simulation" then
        R.simulationRate,db.simulationSpeed=percent/100,percent
    else
        R.clockBase,R.clockAt=liveClock(now),now
        R.effectRate,db.effectSpeed=percent/100,percent
    end
    return true
end

local function setEffect(level)
    db.effekt=level
    invalidateProfiles()
end

-- One request at a time. Only an interrupted setup has a draft to resume.
local panel
local function cancelSetup()
    panel=nil
end
local function completeSetup()
    panel=nil
    SkycoatDB.effectSetupComplete=true
end
local function applySetup(level,percent)
    interruptBenchmarkPreview()
    setSpeed("simulation",percent)
    if level~=db.effekt then setEffect(level) end
    completeSetup()
    refresh()
    A.refreshOptions()
end
local function suspendSetup()
    if panel=="shown" then
        panel="suspended"
        A.suspendOnboarding()
    end
end
openRequestedPanel=function()
    if not panel or panel=="shown" or R.outOfWorld or loadingScreen or layoutLocked() then return end
    if panel=="options" then
        if A.registerOptions() and A.openOptions() then panel=nil end
    elseif panel=="suspended" then
        panel="shown"
        A.resumeOnboarding()
    elseif panel=="repeat" and not A.closeOptionsForSetup() then
        panel=nil
    else
        panel="shown"
        A.showOnboarding(SkycoatDB,applySetup,completeSetup,cancelSetup)
    end
end
requestOptions=function()
    if panel=="shown" or panel=="suspended" then A.cancelOnboarding() end
    panel="options"
    openRequestedPanel()
end

local function requestLayout(keys)
    if not ready or R.outOfWorld then return end
    for key in pairs(keys) do
        if enabled(key) then A.weatherProfileChanged(key) end
    end
end
function A.wakeProfileDriver()
    if ready and db.enabled then wakeDriver() end
end
function A.profileClassChanged(id,on)
    if profiles:classChanged(id,on) and ready then R.nextDraw=0; wakeDriver() end
end
local function markProfileDirty(key,retire)
    if not enabled(key) then
        profileDirty[key]=nil
        if profiles:unbind(key) then wakeDriver() end
    elseif R.combat or (InCombatLockdown and InCombatLockdown()) then
        profileDirty[key]=true
        local changed
        if retire then changed=profiles:unbind(key)
        else changed=profiles:checkVisibility(key) end
        if changed then wakeDriver() end
    elseif not profileDirty[key] then
        profileDirty[key]=true
        wakeDriver()
    end
end
function A.weatherProfileChanged(key,_,retire)
    if not A.readableProfileValue(key) or type(key)~="string" or not ready then return end
    markProfileDirty(key,retire)
    if key=="xp" and A.builtinWeatherTargetActive("actionbar") then
        -- Keep the prepared main panel available for XP changes in combat.
        markProfileDirty("actionbar")
    end
    if key=="minimap" and A.hasWeatherProfile("minimapHeader") then markProfileDirty("minimapHeader",retire) end
    if key=="minimap" or key=="minimapHeader" then
        for _,id in ipairs(A.minimapControls) do
            if A.hasWeatherProfile(id) then markProfileDirty(id,retire) end
        end
    end
end
-- Optional artwork and UI integrations can depend on Skycoat and register
-- their fixed profiles without access to the addon's private namespace.
SkycoatWeatherProfiles = {
    WhenAddonLoaded=A.whenAddonLoaded,
    RegisterTarget=A.registerWeatherTarget, RegisterProfile=A.registerWeatherProfile,
    RegisterParticleClass=A.registerParticleClass,
    RegisterActionBarPalette=A.registerActionBarPalette, RegisterClass=A.registerProfileClass, Invalidate=A.weatherProfileChanged,
}

local function activate(mode)
    local previous=R.mode=="live" and R.real or R.sim
    R.previewAsleep=nil
    R.mode=mode; R.play,R.modelPlay,R.scenePlay=0,0,0; R.playAt=GetTime(); R.ticks=0
    if mode=="live" then readLive(R.playAt)
    else
        local seed=db.seedRandom and newSeed() or db.seed
        R.sim=A.newWeatherState(seed)
        if mode=="loop" then
            sampleLoop(R.sim,0,0)
        else
            local m,k,n,g,day,thermal,_,ambient=sceneAt(0)
            A.advanceWeather(R.sim,m,k,n,g,0,day,thermal,ambient)
        end
    end
    local state=mode=="live" and R.real or R.sim
    if not previous or previous.seed~=state.seed then profiles:invalidateVariants() end
    refresh()
end

local function initialize()
    if type(SkycoatDB)~="table" then SkycoatDB={} end
    db=SkycoatDB
    A.profileSettings=db
    if type(db.effectSetupComplete)~="boolean" then
        -- Earlier releases already saved account settings, including effect strength.
        db.effectSetupComplete=next(db)~=nil
    end
    if not A.finite(db.effectSpeed) then db.effectSpeed=100 end
    db.effectSpeed=math.max(0,math.min(300,math.floor(db.effectSpeed+.5)))
    R.effectRate=db.effectSpeed/100
    if not A.finite(db.simulationSpeed) then db.simulationSpeed=100 end
    db.simulationSpeed=math.max(0,math.min(200,math.floor(db.simulationSpeed+.5)))
    R.simulationRate=db.simulationSpeed/100
    if not A.effectProfiles[db.effekt] then db.effekt=2 end
    if type(db.enabled)~="boolean" then db.enabled=true end
    if type(db.minimapIcon)~="boolean" then db.minimapIcon=true end
    if type(db.fractures)~="boolean" then db.fractures=true end
    for _,key in ipairs({"reduced","blitz","seedRandom"}) do if type(db[key])~="boolean" then db[key]=false end end
    if not A.finite(db.seed) or db.seed<1 or db.seed>2147483646 then db.seed=1729 end
    if type(db.calibration)~="table" then db.calibration={} end
    -- Drop obsolete account preferences without touching the player's profile.
    db.snowfallBackend,db.wischen=nil,nil
    -- Deposits, fracture timers and queued weather belong to this UI session.
    R.real=A.newWeatherState(newSeed())
    for _,key in ipairs(A.moduleKeys) do
        if type(db[key])~="boolean" then db[key]=true end
    end
    ready=true
    A.registerOptions()
end
local function registerOptional(event)
    if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(event) then return false end
    local ok,result=pcall(driver.RegisterEvent,driver,event)
    return ok and result~=false
end
for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","ZONE_CHANGED",
    "ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do driver:RegisterEvent(event) end
local single,chatKeys={}, {}
for key in pairs(A.weatherTargets) do single[key]={[key]=true} end
for _,key in ipairs(A.chatWindowKeys) do chatKeys[key]=true end
-- Blizzard can load or reposition the entire bar stack in one operation.
local barKeys={xp=true}
for _,group in ipairs({A.actionBarNames,A.actionCaps,A.actionUtilities}) do
    for key in pairs(group) do barKeys[key]=true end
end
local addonLayouts={Blizzard_Minimap=single.minimap,Blizzard_ObjectiveTracker=single.tracker,
    Blizzard_StatusTrackingBar=single.xp,Blizzard_UnitFrame={player=true,target=true},Blizzard_ActionBar=barKeys,
    Blizzard_ChatFrameBase=chatKeys}
local barEvents={UPDATE_SHAPESHIFT_FORM=true,UPDATE_BONUS_ACTIONBAR=true,UPDATE_OVERRIDE_ACTIONBAR=true,
    UPDATE_VEHICLE_ACTIONBAR=true,PLAYER_SPECIALIZATION_CHANGED=true,PET_BATTLE_OPENING_START=true,
    PET_BATTLE_CLOSE=true,GAME_PAD_ACTIVE_CHANGED=true,INPUT_DEVICE_INTERFACE_TRANSITION=true}
if EventRegistry and EventRegistry.RegisterCallback then
    local function keybindChanged() requestLayout(barKeys) end
    EventRegistry:RegisterCallback("QuickKeybindFrame.QuickKeybindModeEnabled",keybindChanged,A)
    EventRegistry:RegisterCallback("QuickKeybindFrame.QuickKeybindModeDisabled",keybindChanged,A)
    EventRegistry:RegisterCallback("EditMode.Enter",function()
        R.editing=true
        suspendSetup()
        if ready then clearProfiles(); wakeDriver() end
    end,A)
    EventRegistry:RegisterCallback("EditMode.Exit",function()
        R.editing=nil
        if ready then A.deferLayoutRefresh() end
    end,A)
end
for event in pairs(barEvents) do registerOptional(event) end
weatherEvent=registerOptional("WEATHER_CHANGED")
firstFrameEvent=registerOptional("FIRST_FRAME_RENDERED")
if registerOptional("LOADING_SCREEN_DISABLED") then registerOptional("LOADING_SCREEN_ENABLED") end
registerOptional("ADDON_ACTION_BLOCKED")
registerOptional("ADDON_ACTION_FORBIDDEN")
-- Session-only evidence for /skycoat status. Never call back into the
-- affected frame or print messages from a protected action notification.
local restrictionCount,firstRestriction,lastRestriction=0
for _,event in ipairs({"PLAYER_TARGET_CHANGED","UNIT_CLASSIFICATION_CHANGED","DIEL_CYCLE_CHANGED","UI_SCALE_CHANGED",
    "DISPLAY_SIZE_CHANGED","CVAR_UPDATE","EDIT_MODE_LAYOUTS_UPDATED","UPDATE_CHAT_WINDOWS","UPDATE_FLOATING_CHAT_WINDOWS"}) do
    registerOptional(event)
end
driver:SetScript("OnEvent",function(_,event,arg,action)
    if event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
        if A.readableProfileValue(arg) and (arg==addonName or arg=="Skycoat_Palettes" or arg=="Skycoat_Benchmark") then
            restrictionCount=restrictionCount+1
            if not A.readableProfileValue(action) or type(action)~="string" or action=="" then action=event end
            lastRestriction=arg.." "..action
            firstRestriction=firstRestriction or lastRestriction
        end
        return
    end
    if event=="ADDON_LOADED" then
        A.addonModuleLoaded(arg)
        if not ready and arg==addonName then initialize(); return end
        if not ready then return end
        if arg=="Blizzard_Settings_Shared" then A.registerOptions(); openRequestedPanel()
        elseif addonLayouts[arg] then
            if arg=="Blizzard_Minimap" then A.updateMinimapButton(SkycoatDB,requestOptions) end
            requestLayout(addonLayouts[arg])
        end
        return
    end
    if not ready then return end
    local now=GetTime()
    if event=="PLAYER_LOGIN" then
        if not R.clockAt and not db.effectSetupComplete then panel="setup" end
    elseif event=="LOADING_SCREEN_ENABLED" then
        loadingScreen=true
        suspendSetup()
    elseif event=="LOADING_SCREEN_DISABLED" or event=="FIRST_FRAME_RENDERED" then
        if event=="FIRST_FRAME_RENDERED" and loadingScreen then return end
        loadingScreen=false
        if startLiveClocks(now) then schedule(now) end
        openRequestedPanel()
    elseif event=="PLAYER_LEAVING_WORLD" then
        suspendSetup()
        suspendPreview(now)
        R.outOfWorld=true
        clearProfiles()
        stopDriver()
    elseif R.outOfWorld and event~="PLAYER_ENTERING_WORLD" then return
    elseif event=="PLAYER_REGEN_DISABLED" then
        R.combat=true
        suspendSetup()
        for key in pairs(profileDirty) do
            if profiles:checkVisibility(key) then wakeDriver() end
        end
    elseif event=="PLAYER_REGEN_ENABLED" then
        R.combat=false
        A.updateMinimapButton(SkycoatDB,requestOptions)
        if next(profileDirty) or R.layoutPending then wakeDriver() end
        openRequestedPanel()
    elseif event=="CVAR_UPDATE" then
        if type(arg)=="string" and arg:lower()=="rotateminimap" then A.weatherProfileChanged("minimap",nil,true) end
    elseif event=="PLAYER_TARGET_CHANGED" or event=="UNIT_CLASSIFICATION_CHANGED" then
        if event=="PLAYER_TARGET_CHANGED" or A.readableProfileValue(arg) and arg=="target" then requestLayout(single.target) end
    elseif barEvents[event] then
        requestLayout(barKeys)
        if event=="UPDATE_SHAPESHIFT_FORM" or event=="PLAYER_SPECIALIZATION_CHANGED" then requestLayout(single.player) end
    elseif event=="UPDATE_CHAT_WINDOWS" or event=="UPDATE_FLOATING_CHAT_WINDOWS" then requestLayout(chatKeys)
    elseif event=="EDIT_MODE_LAYOUTS_UPDATED" or event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then
        A.deferLayoutRefresh()
    else
        if event=="PLAYER_ENTERING_WORLD" then
            -- The screen may already have closed before world entry.
            R.clockAt=R.clockAt or now
            R.outOfWorld=false
            if loadingScreen==false then startLiveClocks(now) end
            R.combat=InCombatLockdown and InCombatLockdown()
            invalidateProfiles()
            A.updateMinimapButton(SkycoatDB,requestOptions)
            openRequestedPanel()
        end
        if event=="PLAYER_ENTERING_WORLD" or event:find("^ZONE_CHANGED") then A.invalidateZoneClimate() end
        if event=="WEATHER_CHANGED" then R.events=R.events+1 end
        readLive(now,timeLeft,true)
        refresh()
    end
end)

local modes=A.modeNames
local airNames={cold="cold",mild="mild"}
local levels={leicht=1,mittel=2,stark=3}
local effectLevels={gering=1,balanced=2,immersiv=3,["1"]=1,["2"]=2,["3"]=3}
local kinds={klar="clear",regen="rain",schnee="snow",sandsturm="sand",sonstiges="misc",unbekannt="unknown",
    sturm="storm",gewitter="storm",nebel="fog",frost="frost",tau="dew",wind="wind"}
local phases={morgen=390,tag=780,daemmerung=1170,nacht=1380}
local function timeArgument(w)
    if phases[w] then return phases[w] end
    local h,m=w:match("^(%d%d?):(%d%d)$")
    h,m=tonumber(h),tonumber(m)
    if h and h<24 and m<60 then return h*60+m end
end
local function timeText(m) return m and ("%02d:%02d"):format(math.floor(m/60)%24,math.floor(m)%60) or "Time unknown" end
local function hasLevel(k) return k~="clear" and k~="unknown" and k~="indoors" end
local function label(k,n) return A.weatherNames[k]..(n and " · "..A.levelNames[n] or "") end
local function airText(thermal,place)
    local air=type(thermal)=="number" and ("%+d °C"):format(thermal) or (airNames[thermal] or "automatic")
    return place and (place.." · "..air) or air
end
local function metalText(celsius)
    if celsius then return (" · Frame %+.1f °C"):format(celsius) end
    return ""
end
local function ambientText(profile)
    if not profile then return "" end
    local sand=A.sandyGround(profile) and " · sandy ground" or ""
    local fog=profile.fog and (" · Local fog %d%%"):format(math.floor(profile.fog*100+.5)) or ""
    return (" · Humidity %d%%"):format(math.floor(profile.humidity*100+.5))..sand..fog
end
local function describeClimate()
    local l=R.live
    if l.thermal==nil then
        say("Player zone · "..(l.place or "Unknown location").." · Climate profile unavailable")
    else
        local climate=l.climateSource=="shelter" and "Frozen shelter" or l.indoors and "Indoor climate" or "Zone climate"
        say("Player zone · "..airText(l.thermal,l.place).." · "..climate.." (model)"..
            (l.climateSource=="parent" and " · inherited from parent zone" or "")..ambientText(l.ambient)
            ..metalText(R.mode=="live" and R.real.surfaceC))
    end
end
local function manual(m,k,n,thermal,copyWeather,place,base,humidity)
    local t=R.manual
    local now=GetTime()
    local previous=R.mode=="live" and R.real or R.sim
    if R.mode~="live" and not R.paused then simulation(now) end
    if R.mode=="live" then
        syncReal(now)
        if copyWeather then
            -- A temperature probe starts with the actual wet footprint and
            -- independent material buffers. Live weather continues in R.real.
            R.sim=A.restoreWeatherState(A.saveWeatherState(R.real),R.real.seed)
        else R.sim=A.newWeatherState(db.seedRandom and newSeed() or db.seed) end
    end
    if previous.seed~=R.sim.seed then profiles:invalidateVariants() end
    if R.mode~="test" then
        R.ticks,R.play,R.modelPlay,R.scenePlay=0,0,0,0
        R.playAt=now
    end
    R.mode="test"
    t.minute,t.kind,t.level,t.thermal,t.place=m,k,n,thermal,place
    t.zoneAmbient,t.humidityOverride=base,humidity
    t.ambient=humidity and {humidity=humidity,sand=base and base.sand or 0,fog=base and base.fog} or base
    if R.simulationRate>0 or not R.sim.kind then A.advanceWeather(R.sim,m,k,n,1,0,nil,thermal,t.ambient) end
    refresh()
    say("Manual test · "..timeText(m).." · "..label(k,n).." · Simulated air "..airText(thermal,place)..ambientText(t.ambient))
end
local function currentSelection()
    if R.mode=="live" then
        local l=R.live
        return l.minute or (l.day==false and 1380 or 780),l.indoors and "clear" or l.kind,l.level,1,l.day,l.thermal,l.place,l.ambient
    elseif R.mode=="test" then
        local t=R.manual
        return t.minute,t.kind,t.level,1,t.day,t.thermal,t.place,t.zoneAmbient,t.humidityOverride
    end
    return sceneAt(presentationTime(GetTime()))
end
local function nameKey(text)
    -- Lua 5.1 lowercases bytes using the host locale. Keep UTF-8 bytes intact.
    return (text:gsub("’","'"):gsub("Ä","ae"):gsub("ä","ae"):gsub("Ö","oe"):gsub("ö","oe")
        :gsub("Ü","ue"):gsub("ü","ue"):gsub("ß","ss"):gsub("[A-Z]",string.lower)
        :gsub("%s+"," "):match("^%s*(.-)%s*$"))
end
local function probeZone(name)
    local wanted=nameKey(name)
    for place,temperature in pairs(A.climateCatalog.names) do
        if nameKey(place)==wanted then
            interruptBenchmarkPreview()
            local m,k,n=currentSelection()
            manual(m,k,n,temperature,true,place,A.climateCatalog.ambientByName[place])
            return
        end
    end
    say("No climate profile found for that name. See Zonenklima.md for supported names.")
end
local function signal()
    local l=R.live
    return timeText(l.minute).." · native day/night signal "..(l.day==nil and "unknown" or (l.day and "Day" or "Night"))
end
local function referenceText(ref,i)
    if type(ref)=="table" and A.finite(ref[i]) then return tostring(ref[i]) end
    return "–"
end
local function measurements()
    local l=R.live
    local ref=type(db.calibration)=="table" and db.calibration[l.clientKind]
    say("Client · "..label(l.clientKind,l.clientLevel).." · Type "..tostring(l.id or "–").." · Raw intensity "..tostring(l.raw or "–"))
    if not l.source then return end
    if type(ref)=="table" then
        say(("Measured references for %s · Light %s · Moderate %s · Heavy %s"):format(A.weatherNames[l.clientKind],
            referenceText(ref,1),referenceText(ref,2),referenceText(ref,3)))
    end
    local source=l.source=="native" and "Automatic (native 0–1)"
        or l.source=="manual" and "Measured references (/skycoat measure auto to switch)"
        or (l.raw and "Light is used because the reading is outside 0–1." or "Light is used while the client intensity is unavailable.")
    say(("%s · Live precipitation %.1f%%"):format(source,l.power*100)..(l.indoors and " · sheltered" or ""))
end
local function status()
    local now=GetTime()
    readLive(now)
    local t=presentationTime(now)
    local m,k,n,_,_,thermal,place,ambient=sceneAt(t)
    say(modes[R.mode].." · "..timeText(m).." · "..label(k,n).." · Effect "..A.effectProfileNames[db.effekt]
        ..(R.mode~="live" and (" · Seed "..R.sim.seed.." · Air "..airText(thermal,place)..ambientText(ambient)..metalText(R.sim.surfaceC)) or ""))
    if R.mode=="demo" then
        local chapter=A.demoChapter(t,R.sim.seed)
        say(("Weather journey · %s · %d / %d s"):format(chapter,t%A.period.demo,A.period.demo))
    end
    say("Client · "..signal().." · WEATHER_CHANGED "..(weatherEvent and (R.events.." received") or "unavailable"))
    describeClimate()
    local parts={}
    for _,k in ipairs(A.moduleKeys) do
        local active=profiles:isBound(k)
        local members
        if k=="actionbar" then
            members={}
            for i=1,8 do
                local key=i==1 and k or k..i
                if profiles:isBound(key) then members[#members+1]=tostring(i) end
            end
            for _,key in ipairs({"actioncapleft","actioncapright"}) do
                if profiles:isBound(key) then members[#members+1]=A.actionCaps[key] end
            end
            for _,key in ipairs({"actionmenu","actionbags"}) do
                if profiles:isBound(key) then members[#members+1]=A.actionUtilities[key] end
            end
            active=#members>0
        elseif k=="next" then
            members={}
            if active then members[#members+1]="Tracker" end
            if profiles:isBound("nextpicker") then members[#members+1]="Picker" end
            active=#members>0
        elseif k=="chat" then
            members={}
            for i,key in ipairs(A.chatWindowKeys) do
                if profiles:isBound(key) then members[#members+1]=tostring(i) end
            end
            active=#members>0
        end
        local state=not db[k] and "off" or (active and "active" or "idle")
        if k=="xp" and db.xp and not active then
            if A.xpWeatherSpan()=="COVERED" then state="covered (bars 2 + 3)"
            elseif A.xpLayoutStatus then state=state.." ("..A.xpLayoutStatus..")" end
        end
        local source=profiles:boundLayout(k)
        if source then state=state.." ("..source..")" end
        if members and active then state=state.." ["..table.concat(members,", ").."]" end
        parts[#parts+1]=A.moduleNames[k].." "..state
    end
    say(table.concat(parts," · "))
    if db.chat and A.chatLayoutStatus then
        local layout=profiles:boundLayout("chat") or A.chatLayoutStatus.chat or "no registered edge"
        say(("ChatFrame1 · %s · Visible layers %d"):format(layout,profiles:visibleRegionCount("chat")))
    end
    if restrictionCount>0 then
        say(("Restricted actions this session · %d · First %s · Last %s"):format(
            restrictionCount,firstRestriction,lastRestriction))
    end
    say("Skycoat "..(db.enabled and "on" or "off").." · Motion "..(db.reduced and "reduced" or "normal")
        .." · Simulation "..db.simulationSpeed.."%")
    measurements()
end
local function help()
    say("/skycoat options · Open settings. /skycoat setup · Repeat setup.")
    say("/skycoat effect <subtle|balanced|immersive> · Select a profile.")
    say("/skycoat live · demo · extended · edges · loop · thaw · forge · climate-tour · sandstorm · material")
    say("/skycoat test <HH:MM|morning|day|dusk|night> <weather> [light|moderate|heavy]")
    say("/skycoat time <time> · weather <weather> · intensity <level>")
    say("Weather · clear, rain, snow, sandstorm, other, unknown, storm, fog, frost, wind")
    say("/skycoat temperature <cold|mild|auto> · humidity <0–100|auto>")
    say("/skycoat climate [zone name] · Show live climate or try a zone. /skycoat status · Show current state.")
    say("/skycoat on · off · icon <on|off> · motion <reduced|normal> · lightning <on|off> · fractures <on|off>")
    say("/skycoat simulation <0-200> · Material development. /skycoat speed <0-300> · Effect motion.")
    say("/skycoat module <minimap|tracker|player|target|actionbar|xp|chat|next|nextbar> <on|off>")
    if benchmark then say("/skybench · Open benchmark controls and results.") end
    say("/skycoat seed <number|fixed|random> · measure [auto|manual|light|moderate|heavy] · Live intensity.")
end

local commandAliases={
    options="optionen", effect="effekt", time="zeit", weather="wetter", intensity="staerke",
    temperature="temperatur", humidity="feuchte", climate="klima", icon="symbol",
    module="modul", motion="bewegung", lightning="blitz", measure="messen",
    on="an", off="aus",
}
for mode, command in pairs(A.modeCommands) do commandAliases[command]=mode end

local argumentAliases={
    morning="morgen", day="tag", dusk="daemmerung", night="nacht",
    clear="klar", rain="regen", snow="schnee", sandstorm="sandsturm", sand="sandsturm", other="sonstiges", misc="sonstiges",
    unknown="unbekannt", storm="gewitter", fog="nebel", dew="tau",
    light="leicht", moderate="mittel", heavy="stark", subtle="gering", immersive="immersiv",
    cold="kalt", on="an", off="aus", reduced="weniger", random="zufall", fixed="fest",
}
SLASH_SKYCOAT1="/skycoat"
local function command(input)
    if not ready or not R.clockAt then return end
    local words={}
    for w in nameKey(input or ""):gmatch("%S+") do words[#words+1]=w end
    local cmd=commandAliases[words[1]] or words[1]
    local arg=argumentAliases[words[2]] or words[2]
    local third=argumentAliases[words[3]] or words[3]
    if cmd=="benchmark" then
        if #words>3 then help(); return end
        if benchmark then return benchmark.command(arg,third) end
        say("Enable the optional Skycoat Benchmark addon to use this command.")
        return
    elseif cmd=="modul" then
        local aliases={spieler="player",ziel="target",aktionsleiste="actionbar",nextleiste="nextbar"}
        arg=aliases[arg] or arg
    end
    if cmd=="speed" or cmd=="simulation" then
        local limit=cmd=="simulation" and 200 or 300
        local percent=tonumber(arg)
        if #words~=2 or not A.finite(percent) or percent<0 or percent>limit or percent~=math.floor(percent) then
            say(("Usage: /skycoat %s <0-%d>"):format(cmd,limit))
            return
        end
        interruptBenchmarkPreview()
        if setSpeed(cmd,percent) then refresh() end
        return
    end
    if modes[cmd] and cmd~="test" and #words==1 then
        interruptBenchmarkPreview()
        activate(cmd); say(modes[cmd]..(cmd=="live" and " · current game data." or (" · Simulation · Seed "..R.sim.seed)))
    elseif cmd=="klima" then
        if arg then probeZone(input:match("^%s*%S+%s+(.+)$"))
        else readLive(GetTime()); describeClimate() end
    elseif (cmd=="test" and kinds[third]=="dew") or (cmd=="wetter" and kinds[arg]=="dew") then
        say("Humidity is climate information only. Use /skycoat climate for details or test rain to see water.")
    elseif cmd=="test" and (#words==3 or #words==4) then
        local m,k,n=timeArgument(arg),kinds[third],levels[argumentAliases[words[4]] or words[4] or "leicht"]
        if not m or not k or not n or (not hasLevel(k) and words[4]) then help(); return end
        interruptBenchmarkPreview()
        local selection=R.mode=="test" and R.manual or nil
        manual(m,k,hasLevel(k) and n or nil,selection and selection.thermal,false,selection and selection.place,
            selection and selection.zoneAmbient,selection and selection.humidityOverride)
    elseif (cmd=="zeit" or cmd=="wetter" or cmd=="staerke" or cmd=="temperatur" or cmd=="feuchte") and #words==2 then
        local m,k,n,_,_,thermal,place,base,humidity=currentSelection()
        if cmd=="zeit" then m=timeArgument(arg)
        elseif cmd=="wetter" then k=kinds[arg]; n=hasLevel(k) and (n or 1) or nil
        elseif cmd=="feuchte" then
            if arg=="auto" then humidity=nil
            else
                local percent=tonumber(arg:match("^(%d+)%%?$"))
                if not percent or percent>100 then say("Humidity must be a whole percentage from 0 to 100, or auto."); return end
                humidity=percent/100
            end
        elseif cmd=="temperatur" then
            if arg=="kalt" then thermal="cold"
            elseif arg=="mild" then thermal="mild"
            elseif arg=="auto" or arg=="automatisch" then thermal=nil
            else help(); return end
        else
            if not hasLevel(k) then say(label(k).." has no intensity level."); return end
            n=levels[arg]
        end
        if not m or not k or (hasLevel(k) and not n) then help(); return end
        -- Re-read the restored weather and time before applying a relative edit.
        if A.interruptBenchmarkPreview then A.interruptBenchmarkPreview(); return command(input) end
        manual(m,k,n,thermal,cmd=="temperatur" or cmd=="feuchte",cmd~="temperatur" and place or nil,base,humidity)
    elseif cmd=="setup" and #words==1 then
        if panel~="shown" and panel~="suspended" then panel="repeat" end
        openRequestedPanel()
        if R.combat or (InCombatLockdown and InCombatLockdown()) then say("Setup will open after combat.") end
    elseif (cmd=="effekt" or cmd=="optionen") and #words==1 then
        requestOptions()
        if R.combat or (InCombatLockdown and InCombatLockdown()) then say("Settings will open after combat.") end
    elseif cmd=="symbol" and #words==2 and (arg=="an" or arg=="aus") then
        interruptBenchmarkPreview()
        db.minimapIcon=arg=="an"
        A.updateMinimapButton(SkycoatDB,requestOptions)
        refresh()
    elseif cmd=="effekt" and #words==2 and (effectLevels[arg] or levels[arg]) then
        interruptBenchmarkPreview()
        setEffect(effectLevels[arg] or levels[arg])
        refresh()
        say("Effect intensity "..A.effectProfileNames[db.effekt]..".")
    elseif (cmd=="aus" or cmd=="an") and #words==1 then
        interruptBenchmarkPreview()
        db.enabled=cmd=="an"; invalidateProfiles(); refresh(); say("Skycoat "..(db.enabled and "on" or "off")..".")
    elseif cmd=="modul" and #words==3 and A.moduleNames[arg] and (third=="an" or third=="aus") then
        interruptBenchmarkPreview()
        db[arg]=third=="an"
        if arg=="next" then db.nextbar=db.next end
        for key in pairs(A.weatherTargets) do
            local setting = A.moduleSettingKey(key)
            if setting == arg or arg == "next" and setting == "nextbar" then
                profileDirty[key] = true
                if not db[setting] then profiles:unbind(key) end
            end
        end
        refresh(); say(A.moduleNames[arg].." "..(db[arg] and "on" or "off")..".")
    elseif cmd=="bewegung" and #words==2 and (arg=="weniger" or arg=="normal") then
        interruptBenchmarkPreview()
        db.reduced=arg=="weniger"; refresh(); say("Motion "..(db.reduced and "reduced" or "normal")..".")
    elseif cmd=="fractures" and #words==2 and (arg=="an" or arg=="aus") then
        interruptBenchmarkPreview()
        db.fractures=arg=="an"
        refresh()
        say("Material fractures "..(db.fractures and "on" or "off")..".")
    elseif cmd=="blitz" and #words==2 and (arg=="an" or arg=="aus") then
        interruptBenchmarkPreview()
        db.blitz=arg=="an"; refresh(); say("Lightning reflections "..(db.blitz and "on" or "off")..".")
    elseif cmd=="seed" and #words==2 then
        local n=tonumber(arg)
        if arg~="zufall" and arg~="fest" and not (A.finite(n) and n==math.floor(n) and n>=1 and n<=2147483646) then
            say("Seed must be an integer from 1 to 2147483646, fixed, or random."); return
        end
        interruptBenchmarkPreview()
        db.seedRandom=arg=="zufall"
        if n then db.seed=n end
        if R.mode~="live" then activate(R.mode) end
        say(db.seedRandom and "A new seed is chosen each time a demo starts." or ("Fixed seed "..db.seed.."."))
    elseif cmd=="messen" and (not arg or (#words==2 and (levels[arg] or arg=="auto" or arg=="manual"))) then
        if arg then interruptBenchmarkPreview() end
        readLive(GetTime())
        if arg then
            if R.mode~="live" then say("Switch to /skycoat live before changing weather references."); return end
            if not R.live.source then say("Wait for rain, snow or a sandstorm."); return end
            if type(db.calibration)~="table" then db.calibration={} end
            local ref=db.calibration[R.live.clientKind]
            if arg=="auto" or arg=="manual" then
                if arg=="manual" and not A.validCalibration(ref) then
                    say("Manual mode needs three ordered references for this weather type."); return
                end
                if type(ref)=="table" then ref.auto=arg=="auto" or nil end
            elseif not A.measure(db.calibration,R.live.clientKind,levels[arg],R.live.raw) then
                say("Could not save the measurement. Raw intensity must be readable and references must be strictly ordered."); return
            end
            readLive(GetTime()); refresh()
        end
        measurements()
    elseif cmd=="status" then status()
    else help() end
end


function A.runOptionCommand(input)
    command(input)
    if ready then A.refreshOptions() end
end
SlashCmdList.SKYCOAT=A.runOptionCommand

-- The optional benchmark companion is separate from the two release addons.
function Skycoat_RegisterBenchmark(controller)
    benchmark=controller
    return A,wrapDriver,benchmarkContext,say,function(overrides,scene)
        local now=GetTime()
        suspendPreview(now)
        local previousDB,previousMode,previousManual=db,R.mode,R.manual
        local previousSim,previousPlay,previousModelPlay,previousTicks,previousScene=R.sim,R.play,R.modelPlay,R.ticks,R.scenePlay
        syncReal(now)
        flushLiveRemainder(now)
        local oldRate,oldSimulation=R.effectRate,R.simulationRate
        local oldClock,oldClockAt=R.clockBase,R.clockAt
        db=setmetatable(overrides,{__index=previousDB})
        A.profileSettings=db
        R.clockBase,R.clockAt=liveClock(now),now
        R.effectRate,R.simulationRate=db.effectSpeed/100,db.simulationSpeed/100
        clearProfiles()
        invalidateProfiles()
        R.manual=scene
        activate("test")
        A.refreshOptions()
        local function restoreScene()
            clearProfiles()
            db,R.manual,R.mode=previousDB,previousManual,previousMode
            A.profileSettings=db
            R.effectRate,R.simulationRate=oldRate,oldSimulation
            R.clockBase,R.clockAt=oldClock,oldClockAt
            invalidateProfiles()
            R.sim,R.play,R.modelPlay,R.ticks,R.scenePlay=previousSim,previousPlay,previousModelPlay,previousTicks,previousScene
            R.playAt=GetTime()
            refresh()
            A.refreshOptions()
        end
        local function finishWarmup()
            -- End the controlled warm-up at its actual frame boundary.
            if R.mode=="test" and R.manual==scene then simulation(GetTime()) end
            scene.simulationRate=nil
        end
        return restoreScene,finishWarmup
    end
end
