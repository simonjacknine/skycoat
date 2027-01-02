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
local function integrate(input,dt,thermalGap)
    R.liveDirty=true
    local s,air=R.real,input.thermal or "unlocated"
    if thermalGap then
        -- Sample the changing metal temperature at the normal live cadence.
        -- Split the slice touching 0 °C so it cannot freeze and thaw at once.
        local old=s.surfaceC or -12*s.cold
        local crossing=type(air)=="number" and old*air<0 and math.log(1-old/air)/.21
        local at=0
        while at<dt-.000001 do
            local finish=math.min(dt,at+.1)
            if crossing and crossing>at and crossing<finish then
                A.advanceWeather(s,input.minute,input.kind,input.level,1,crossing-at,input.day,air,input.ambient,input.power)
                at=crossing
            end
            A.advanceWeather(s,input.minute,input.kind,input.level,1,finish-at,input.day,air,input.ambient,input.power)
            at=finish
        end
    else
        A.advanceWeather(s,input.minute,input.kind,input.level,1,dt,input.day,air,input.ambient,input.power)
    end
end
local function drainPending(now)
    if not A.liveWorkPending() then return end
    beginBudget(now)
    while first and modelTimeLeft() do
        local entry=first
        integrate(entry,entry.dt,entry.thermalGap)
        modelSteps=modelSteps+1
        entry.steps=entry.steps-1
        if entry.steps==0 then
            first=entry.next
            if not first then last=nil end
            entry.next,freeEntry=freeEntry,entry
        end
    end
end
local function queueLive(input,steps,dt,thermalGap)
    local entry=freeEntry
    if entry then freeEntry=entry.next else entry={profile={}} end
    entry.next,entry.thermalGap=nil,thermalGap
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
local function paletteClock(now)
    local clock=A.effectClock(now)
    if R.mode=="loop" then return A.preview.loopPosition(clock) end
    return clock
end

local function runLiveSteps(now,steps,dt,source,thermalGap)
    source=source or R.live
    beginBudget(now)
    while steps>0 and not first and modelTimeLeft() do
        integrate(source,dt,thermalGap)
        modelSteps=modelSteps+1
        steps=steps-1
    end
    if steps>0 then
        queueLive(source,steps,dt,thermalGap)
    end
end

-- Count hundredths of the ordinary live steps. Carry their actual duration
-- too, since paints, weather events and reduced motion can have different spacing.
local liveCredit,liveRemainder=0,0
local function liveTicksUntilStep(speed)
    return math.ceil((100-liveCredit)/speed)
end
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
    local speed=SkycoatDB.simulationSpeed
    if speed==0 then return end
    if R.paused then
        local duration=liveRemainder+elapsed*speed/100
        liveCredit,liveRemainder=0,0
        -- Only the thermal transient needs short slices. Budget small batches
        -- independently, then use the analytic material curves for the tail.
        local air=(source or R.live).thermal
        if duration>.4 and (first or type(air)~="number" or math.abs((R.real.surfaceC or -12*R.real.cold)-air)>.01) then
            local prefix=math.min(32,duration)
            local batches=math.ceil(prefix/((debugprofilestop or GetTimePreciseSec) and 1 or 4))
            runLiveSteps(now,batches,prefix/batches,source,true)
            duration=duration-prefix
        end
        if duration>0 then runLiveSteps(now,1,duration,source) end
        if first then R.wakeDrain=true end
        return
    end
    if R.idle and not first then
        local duration=liveRemainder+elapsed*speed/100
        liveCredit,liveRemainder=0,0
        return runLiveSteps(now,1,duration,source)
    end
    -- Below 100%, a single scheduled wake can cover several ordinary
    -- 100 ms ticks. Keep their credit so the accumulated duration and
    -- event boundaries match the more frequent driver.
    local steps=math.min(80,math.ceil(elapsed/.4))
    if speed<100 and R.mode=="live" then
        local scheduled=math.min(liveTicksUntilStep(speed),math.floor(elapsed*10+.00001))
        steps=math.max(steps,scheduled)
    end
    local dt=elapsed/steps
    if speed==100 then return runLiveSteps(now,steps,dt,source) end
    local duration=liveRemainder+elapsed*speed/100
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
        R.idle=nil
        if R.mode=="live" then R.nextDraw=0 end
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
    local power=A.weatherPower(kind,level,raw,source,db.calibration)
    l.indoors=A.readIndoors(l.indoors)
    if l.indoors then kind,level,power="indoors",nil,0 end
    local changed=kind~=l.kind or level~=l.level or power~=l.power
    if changed or minute~=l.minute or day~=l.day then flushLiveRemainder(now) end
    if changed then
        R.idle=nil
        if R.mode=="live" then R.nextDraw=0 end
    end
    l.minute,l.day=minute,day
    l.kind,l.level,l.id,l.raw,l.power=kind,level,id,raw,power
    readClimate(now,canContinue or timeLeft,wake,changed)
    R.nextRead=now+4
end

local function syncReal(now)
    if R.paused and now~=R.realAt then readLive(now) else advanceReal(now) end
end

local function sceneAt(t)
    if R.mode~="live" then return A.preview.sceneAt(R,t) end
    local src=R.live
    return src.minute,src.kind,src.level,1,src.day,src.thermal,src.place,src.ambient,src.power
end

local function simulation(now)
    if R.mode=="live" then advanceReal(now); return R.real end
    return A.preview.advance(R,now,A.advanceWeather)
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
local slotsDirty
local refresh,requestOptions,openRequestedPanel,onUpdate
local sleepTimer
local function stopDriver()
    if sleepTimer then sleepTimer:Cancel(); sleepTimer=nil end
    if driver:GetScript("OnUpdate") then driver:SetScript("OnUpdate",nil) end
end
local function wakeDriver()
    if R.outOfWorld then return end
    if sleepTimer then sleepTimer:Cancel(); sleepTimer=nil end
    if driver:GetScript("OnUpdate")~=onUpdate then driver:SetScript("OnUpdate",onUpdate) end
end
-- Grid notifications can run before Blizzard shows or hides the buttons.
-- Coalesce the burst and read the finished state even during lockdown.
local function requestActionSlots()
    if slotsDirty or not ready or R.outOfWorld or R.editing or not db.enabled
        or not (db.actionbar or db.xp and profiles:hasSlotXP()) then return end
    slotsDirty=true
    wakeDriver()
end
local function enabled(key)
    -- Preserve the keyboard layout budget. A bound controller panel still
    -- needs one notification when returning to mouse and keyboard.
    if A.gamepadBars[key] and not profiles:isBound(key) and not A.gamepadInterface() then return false end
    return db.enabled and A.weatherTargets[key] and db[A.moduleSettingKey(key)]~=false and A.hasWeatherProfile(key)
end
local function invalidateProfiles(resize)
    for key in pairs(A.weatherTargets) do
        if enabled(key) then
            profileDirty[key]=resize and "resize" or profileDirty[key] or true
            if resize and (R.combat or InCombatLockdown and InCombatLockdown()) then
                local surface=profiles:boundSurface(key)
                if surface and surface.rig then profiles:checkVisibility(key,true) end
            end
        end
    end
end
local function clearProfiles()
    slotsDirty=nil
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
        -- Validate the ring before the header and the header before its
        -- controls. A dependency can occupy a separate frame's budget.
        if A.moduleSettingKey(key)=="minimap" then
            if profileDirty.minimap then key="minimap"
            elseif profileDirty.minimapHeader then key="minimapHeader" end
        end
        bindCount=bindCount+1
        profileDirty[key]=nil
        if profiles:bind(key,enabled(key),true) then changed=true end
        key=next(profileDirty)
    end
    if changed and A.refreshSurfaceOptions then A.refreshSurfaceOptions() end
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
    -- Suppress intermediate poses while a budgeted sleep interval drains.
    if R.wakeDrain and A.liveWorkPending() then return end
    R.wakeDrain=nil
    if R.paused and not R.wakePending and now~=R.realAt then readLive(now,timeLeft) end
    if R.wakePending or R.wakeDrain then return end
    local rate=db.reduced and 0 or R.effectRate
    local required=force or changed or R.paused
    local sample=required or now+.000001>=R.nextDraw
    R.paused=false
    if not sample and now+.000001<profiles.nextDue then return end
    local state=R.mode=="live" and R.real or R.sim
    local modelRestart=false
    if sample then
        state=simulation(now)
        -- Material time and playback deadlines are independent.
        local modelRate=R.simulationRate
        R.nextDraw=modelRate==0 and math.huge or now+(R.mode=="live" and .1 or .05)
        if R.mode=="live" then
            sample=required or R.liveDirty
            R.liveDirty=nil
            R.idle=not first and not R.climatePending and A.weatherAtRest(state,R.live)
            if R.idle then R.nextDraw=math.huge
            elseif modelRate>0 and modelRate<1 then
                R.nextDraw=now+.1*liveTicksUntilStep(db.simulationSpeed)
            end
            if not sample and now+.000001<profiles.nextDue then return end
        end
        if R.mode=="loop" and modelRate>0 then
            local phase,cycle=A.preview.loopPosition(R.modelPlay)
            R.nextDraw=math.min(R.nextDraw,now+(A.preview.period.loop-phase)/modelRate)
            modelRestart=cycle~=lastModelCycle
            lastModelCycle=cycle
        end
    end
    local clock,cycle=paletteClock(now)
    profiles:update(state,now,clock,sample,rate,modelRestart or cycle and cycle~=lastLoopCycle)
    lastLoopCycle=cycle
    if cycle and rate>0 and profiles.nextDue<math.huge then
        -- A capture boundary can fall between both the model and strip deadlines.
        R.nextDraw=math.min(R.nextDraw,now+(A.preview.period.loop-clock)/rate)
    end
end
local function driverTimer()
    sleepTimer=nil
    wakeDriver()
end
local function schedule(now)
    if R.outOfWorld then stopDriver(); return end
    if not R.realAt then
        if loadingScreen or firstFrameEvent then stopDriver() else wakeDriver() end
        return
    end
    if slotsDirty or A.pendingIntegrationChecks or R.presentationPending or R.climatePending or A.liveWorkPending()
        or (R.inputOptionsPending or next(profileDirty)) and not layoutLocked() then
        wakeDriver()
        return
    end
    local due=math.min(profiles.nextAlpha,A.nextGamepadPoll)
    if not R.paused then due=math.min(due,R.nextDraw,profiles.nextDue,R.nextRead) end
    if due==math.huge then stopDriver(); return end
    local delay=due-now
    if delay>=.024 and C_Timer and C_Timer.NewTimer then
        stopDriver()
        sleepTimer=C_Timer.NewTimer(math.max(.001,delay-.006),driverTimer)
    else wakeDriver() end
end
onUpdate=function()
    local now=GetTime()
    if R.inputOptionsPending and not layoutLocked() then
        R.inputOptionsPending=nil
        A.refreshInputOptions()
    end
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
    if now+.000001>=A.nextGamepadPoll then A.pollGamepad(now) end
    if db.enabled and now+.000001>=profiles.nextAlpha then profiles:pollAlpha(now) end
    if A.pendingIntegrationChecks then A.pendingIntegrationChecks() end
    if slotsDirty then
        slotsDirty=nil
        profiles:refreshActionSlots()
    end
    local force=R.presentationPending
    R.presentationPending=nil
    paint(now,force)
    schedule(now)
end

function A.deferLayoutRefresh()
    invalidateProfiles(true)
    R.layoutPending=true
    wakeDriver()
end
function A.requestInputOptionsRefresh()
    R.inputOptionsPending=true
    wakeDriver()
end
refresh=function()
    if R.outOfWorld then return end
    local now=GetTime()
    paint(now,true)
    schedule(now)
end

-- A controller slider can deliver several selections in one frame. Commit
-- each choice immediately but paint only the final one outside Settings.
local function refreshPresentation()
    if A.demoSlidersVisible() then
        R.presentationPending=true
        wakeDriver()
    else
        refresh()
    end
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

-- Presets only change the prepared artwork. Queue the affected surfaces
-- through the existing layout budget, preserving resize and combat deferrals.
local function queueTier(key)
    if enabled(key) then profileDirty[key]=profileDirty[key] or true end
end

local function setEffect(level)
    db.effekt=level
    for key in pairs(A.weatherTargets) do
        local _,source=A.profileEffectTier(key)
        if source=="global" then queueTier(key) end
    end
end

local function profilesChanged()
    if next(profileDirty) then wakeDriver() end
    A.refreshOptions()
end

function A.setActionBarProfile(level)
    assert(level==0 or A.effectProfiles[level],"invalid action bar profile")
    local previous=A.actionBarProfile()
    if previous==level then return end
    db.actionBarProfile=level~=0 and level or nil
    local oldTier=previous==0 and db.effekt or previous
    local newTier=level==0 and db.effekt or level
    if oldTier~=newTier then
        for key in pairs(A.weatherTargets) do
            if A.moduleSettingKey(key)=="actionbar" and A.surfaceProfile(key)==0 then queueTier(key) end
        end
    end
    profilesChanged()
end

function A.setSurfaceProfile(key,level)
    assert(type(key)=="string" and key~="" and (level==0 or A.effectProfiles[level]),"invalid frame profile")
    if A.surfaceProfile(key)==level then return end
    local previous=A.profileEffectTier(key)
    if type(db.surfaceProfiles)~="table" then db.surfaceProfiles={} end
    db.surfaceProfiles[key]=level~=0 and level or nil
    if not next(db.surfaceProfiles) then db.surfaceProfiles=nil end
    if previous~=A.profileEffectTier(key) then queueTier(key) end
    profilesChanged()
end

function A.resetSurfaceProfiles()
    if not db.surfaceProfiles and not db.actionBarProfile then return end
    for key in pairs(A.weatherTargets) do
        if A.profileEffectTier(key)~=db.effekt then queueTier(key) end
    end
    db.surfaceProfiles,db.actionBarProfile=nil,nil
    profilesChanged()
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
function A.surfaceEffectsChanged(key)
    if profiles:surfaceEffectsChanged(key) and ready then wakeDriver() end
end
function A.profileClassChanged(id,on)
    if profiles:classChanged(id,on) and ready then R.nextDraw=0; wakeDriver() end
end
local function markProfileDirty(key,retire,resize)
    -- Preserve size invalidation across unrelated target and stance events.
    local pending=resize and "resize" or profileDirty[key] or true
    if not enabled(key) then
        profileDirty[key]=nil
        if profiles:unbind(key) then wakeDriver() end
    elseif R.combat or (InCombatLockdown and InCombatLockdown()) then
        profileDirty[key]=pending
        local changed
        if retire then changed=profiles:unbind(key)
        else changed=profiles:checkVisibility(key,pending=="resize") end
        if changed then wakeDriver() end
    else
        if not profileDirty[key] then wakeDriver() end
        profileDirty[key]=pending
    end
end
function A.weatherProfileChanged(key,membership,retire,resize)
    if not A.readableProfileValue(key) or type(key)~="string" or not ready then return end
    markProfileDirty(key,retire,resize)
    if (membership or retire) and A.refreshSurfaceOptions then A.refreshSurfaceOptions() end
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
function A.invalidateAdapter(key)
    A.weatherProfileChanged(key,nil,nil,true)
end
SkycoatWeatherProfiles = {
    RegisterPreview=A.registerPreview,
    WhenAddonLoaded=A.whenAddonLoaded, RegisterIntegration=A.registerIntegration,
    GetIntegrationState=A.integrationState,
    GetLayoutTools=A.getLayoutTools, RegisterPaletteProvider=A.registerPaletteProvider,
    RegisterTarget=A.registerWeatherTarget, RegisterProfile=A.registerWeatherProfile,
    RegisterParticleClass=A.registerParticleClass,
    RegisterActionBarPalette=A.registerActionBarPalette, RegisterClass=A.registerExternalClass, Invalidate=A.invalidateAdapter,
}

local function activate(mode)
    local previous=R.mode=="live" and R.real or R.sim
    R.previewAsleep=nil
    R.mode=mode; R.play,R.modelPlay,R.scenePlay=0,0,0; R.playAt=GetTime(); R.ticks=0
    if mode=="live" then readLive(R.playAt)
    else
        local seed=db.seedRandom and newSeed() or db.seed
        R.sim=A.newWeatherState(seed)
        A.preview.start(R,A.advanceWeather)
    end
    local state=mode=="live" and R.real or R.sim
    if not previous or previous.seed~=state.seed then profiles:invalidateVariants() end
    refreshPresentation()
end

local function initialize()
    if type(SkycoatDB)~="table" then SkycoatDB={} end
    db=SkycoatDB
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
    db.snowfallBackend,db.wischen,db.profileRates=nil,nil,nil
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
for _,group in ipairs({A.actionBarNames,A.actionCaps,A.actionUtilities,A.gamepadBars}) do
    for key in pairs(group) do barKeys[key]=true end
end
local addonLayouts={Blizzard_Minimap=single.minimap,Blizzard_ObjectiveTracker=single.tracker,
    Blizzard_StatusTrackingBar=single.xp,Blizzard_UnitFrame={player=true,target=true},Blizzard_ActionBar=barKeys,
    Blizzard_GamepadActionBars=barKeys,Blizzard_ChatFrameBase=chatKeys}
local barEvents={UPDATE_SHAPESHIFT_FORM=true,UPDATE_BONUS_ACTIONBAR=true,UPDATE_OVERRIDE_ACTIONBAR=true,
    UPDATE_VEHICLE_ACTIONBAR=true,PLAYER_SPECIALIZATION_CHANGED=true,PET_BATTLE_OPENING_START=true,
    PET_BATTLE_CLOSE=true,GAME_PAD_ACTIVE_CHANGED=true,INPUT_DEVICE_INTERFACE_TRANSITION=true}
local slotEvents={ACTIONBAR_SLOT_CHANGED=true,ACTIONBAR_PAGE_CHANGED=true,ACTIONBAR_SHOWGRID=true,
    ACTIONBAR_HIDEGRID=true,UPDATE_SHAPESHIFT_FORMS=true}
if EventRegistry and EventRegistry.RegisterCallback then
    for _,event in ipairs({"PlayerSpellsFrame.OpenFrame","PlayerSpellsFrame.CloseFrame",
        "ProfessionsBookFrame.Show","ProfessionsBookFrame.Hide"}) do
        EventRegistry:RegisterCallback(event,requestActionSlots,A)
    end
    local function keybindChanged()
        requestActionSlots()
        requestLayout(barKeys)
    end
    EventRegistry:RegisterCallback("QuickKeybindFrame.QuickKeybindModeEnabled",keybindChanged,A)
    EventRegistry:RegisterCallback("QuickKeybindFrame.QuickKeybindModeDisabled",keybindChanged,A)
    EventRegistry:RegisterCallback("EditMode.Enter",function()
        R.editing=true
        suspendSetup()
        if ready then clearProfiles(); wakeDriver() end
    end,A)
    EventRegistry:RegisterCallback("EditMode.Exit",function()
        R.editing=nil
        requestActionSlots()
        if ready then A.deferLayoutRefresh() end
    end,A)
end
for event in pairs(barEvents) do registerOptional(event) end
for event in pairs(slotEvents) do registerOptional(event) end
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
        if A.readableProfileValue(arg) and (arg==addonName or arg=="Skycoat_Palettes" or arg=="Skycoat_Preview" or A.integrationPackage(arg)) then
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
    if slotEvents[event] then requestActionSlots(); return end
    local now=GetTime()
    if event=="PLAYER_LOGIN" then
        A.resumeIntegrations(true)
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
            if profiles:checkVisibility(key,profileDirty[key]=="resize") then wakeDriver() end
        end
    elseif event=="PLAYER_REGEN_ENABLED" then
        R.combat=false
        A.resumeIntegrations()
        A.resumePreviewRequest()
        -- A restricted slot may become readable without changing its action.
        requestActionSlots()
        A.updateMinimapButton(SkycoatDB,requestOptions)
        if next(profileDirty) or R.layoutPending or R.inputOptionsPending then wakeDriver() end
        openRequestedPanel()
    elseif event=="CVAR_UPDATE" then
        if type(arg)=="string" and arg:lower()=="rotateminimap" then A.weatherProfileChanged("minimap",nil,true) end
    elseif event=="PLAYER_TARGET_CHANGED" or event=="UNIT_CLASSIFICATION_CHANGED" then
        if event=="PLAYER_TARGET_CHANGED" or A.readableProfileValue(arg) and arg=="target" then requestLayout(single.target) end
    elseif barEvents[event] then
        if event=="INPUT_DEVICE_INTERFACE_TRANSITION" or event=="GAME_PAD_ACTIVE_CHANGED" then
            A.requestInputOptionsRefresh()
        end
        requestActionSlots()
        requestLayout(barKeys)
        if event=="UPDATE_SHAPESHIFT_FORM" or event=="PLAYER_SPECIALIZATION_CHANGED" then requestLayout(single.player) end
    elseif event=="UPDATE_CHAT_WINDOWS" or event=="UPDATE_FLOATING_CHAT_WINDOWS" then requestLayout(chatKeys)
    elseif event=="EDIT_MODE_LAYOUTS_UPDATED" or event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then
        if event=="EDIT_MODE_LAYOUTS_UPDATED" then requestActionSlots() end
        A.deferLayoutRefresh()
    else
        if event=="PLAYER_ENTERING_WORLD" then
            -- The screen may already have closed before world entry.
            R.clockAt=R.clockAt or now
            R.outOfWorld=false
            if loadingScreen==false then startLiveClocks(now) end
            R.combat=InCombatLockdown and InCombatLockdown()
            A.resumeIntegrations()
            invalidateProfiles()
            A.updateMinimapButton(SkycoatDB,requestOptions)
            openRequestedPanel()
        end
        if event=="PLAYER_ENTERING_WORLD" or event:find("^ZONE_CHANGED") then A.invalidateZoneClimate() end
        if event=="WEATHER_CHANGED" then R.events=R.events+1 end
        readLive(now,timeLeft,true)
        if event=="PLAYER_ENTERING_WORLD" then A.resumePreviewRequest() end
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
local function hasLevel(k) return k=="snow" or k=="rain" or k=="sand" or k=="wind" or k=="storm" or k=="fog" end
A.weatherHasLevel=hasLevel
local function label(k,n,power)
    return A.weatherNames[k]..(n and " · "..A.levelNames[n] or "")
        ..(power and (" · %d%%"):format(math.floor(power*100+.5)) or "")
end
local function intensityArgument(kind,word)
    if levels[word] then return levels[word] end
    if kind=="rain" or kind=="snow" then
        local percent=tonumber(word:match("^(%d+)%%$"))
        if percent and percent<=100 then return A.precipitationLevel(percent/100),percent/100 end
    end
end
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
local function manual(input,m,k,n,thermal,copyWeather,place,base,humidity,power)
    if not A.requestPreview(input,say) then return end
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
    A.preview.manual(R,now,A.advanceWeather,m,k,hasLevel(k) and n or nil,thermal,place,base,humidity,power)
    refreshPresentation()
    say("Manual test · "..timeText(m).." · "..label(k,n,power).." · Simulated air "..airText(thermal,place)..ambientText(R.manual.ambient))
end
local function currentSelection()
    if R.mode=="live" then
        local l=R.live
        return l.minute or (l.day==false and 1380 or 780),l.indoors and "clear" or l.kind,l.level,1,l.day,l.thermal,l.place,l.ambient,nil,l.power
    elseif R.mode=="test" then
        local t=R.manual
        return t.minute,t.kind,t.level,1,t.day,t.thermal,t.place,t.zoneAmbient,t.humidityOverride,t.power
    end
    return sceneAt(A.preview.presentationTime(R,GetTime()))
end
local function nameKey(text)
    -- Lua 5.1 lowercases bytes using the host locale. Keep UTF-8 bytes intact.
    return (text:gsub("’","'"):gsub("Ä","ae"):gsub("ä","ae"):gsub("Ö","oe"):gsub("ö","oe")
        :gsub("Ü","ue"):gsub("ü","ue"):gsub("ß","ss"):gsub("[A-Z]",string.lower)
        :gsub("%s+"," "):match("^%s*(.-)%s*$"))
end
local function probeZone(input,name)
    local wanted=nameKey(name)
    for place,temperature in pairs(A.climateCatalog.names) do
        if nameKey(place)==wanted then
            local m,k,n,_,_,_,_,_,_,power=currentSelection()
            manual(input,m,k,n,temperature,true,place,A.climateCatalog.ambientByName[place],nil,power)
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
    local t=R.mode~="live" and A.preview.presentationTime(R,now)
    local m,k,n,_,_,thermal,place,ambient=sceneAt(t)
    say(modes[R.mode].." · "..timeText(m).." · "..label(k,n,R.mode=="test" and R.manual.power).." · Effect "..A.effectProfileNames[db.effekt]
        ..(R.mode~="live" and (" · Seed "..R.sim.seed.." · Air "..airText(thermal,place)..ambientText(ambient)..metalText(R.sim.surfaceC)) or ""))
    if R.mode=="demo" then
        local chapter=A.preview.demoChapter(t,R.sim.seed)
        say(("Weather journey · %s · %d / %d s"):format(chapter,t%A.preview.period.demo,A.preview.period.demo))
    end
    say("Client · "..signal().." · WEATHER_CHANGED "..(weatherEvent and (R.events.." received") or "unavailable"))
    describeClimate()
    if A.profileTextures.lastFailure then say("Last unavailable texture · "..A.profileTextures.lastFailure) end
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
            for _,key in ipairs(A.gamepadBarKeys) do
                if profiles:isBound(key) then members[#members+1]="Gamepad "..A.gamepadBars[key] end
            end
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
    A.integrationStatus(say)
    A.classFailureStatus(say)
    if db.chat and A.chatLayoutStatus then
        local layout=profiles:boundLayout("chat") or A.chatLayoutStatus.chat or "no registered edge"
        say(("ChatFrame1 · %s · Active layers %d"):format(layout,profiles:visibleRegionCount("chat")))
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
    say("Snow and rain also accept 0–100% · /skycoat test night snow 35% · /skycoat intensity 70%")
    say("Weather · clear, rain, snow, sandstorm, other, unknown, storm, fog, frost, wind")
    say("/skycoat temperature <cold|mild|auto> · humidity <0–100|auto>")
    say("/skycoat climate [zone name] · Show live climate or try a zone. /skycoat status · Show current state.")
    say("/skycoat doctor [surface] · Check packages and weather layers. Try /skycoat doctor target.")
    say("/skycoat inspect · Hover over a UI frame outside combat to copy its layout details.")
    A.integrationHelp(say)
    say("/skycoat on · off · icon <on|off> · motion <reduced|normal> · lightning <on|off> · fractures <on|off>")
    say("/skycoat simulation <0-200> · Material development. /skycoat speed <0-300> · Effect motion.")
    say("/skycoat module <"..table.concat(A.moduleKeys,"|").."> <on|off>")
    say("/skycoat seed <number|fixed|random> · measure [auto|manual|reset|light|moderate|heavy] · Live intensity.")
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
    if cmd=="modul" then
        local aliases={spieler="player",ziel="target",aktionsleiste="actionbar"}
        arg=aliases[arg] or arg
    end
    if cmd=="speed" or cmd=="simulation" then
        local limit=cmd=="simulation" and 200 or 300
        local percent=tonumber(arg)
        if #words~=2 or not A.finite(percent) or percent<0 or percent>limit or percent~=math.floor(percent) then
            say(("Usage: /skycoat %s <0-%d>"):format(cmd,limit))
            return
        end
        if setSpeed(cmd,percent) then refresh() end
        return
    end
    if modes[cmd] and cmd~="test" and #words==1 then
        if cmd=="live" then A.cancelPreviewRequest()
        elseif not A.requestPreview(input,say) then return end
        activate(cmd)
        say(modes[cmd]..(cmd=="live" and " · current game data." or (" · Simulation · Seed "..R.sim.seed)))
    elseif cmd=="klima" then
        if arg then probeZone(input,input:match("^%s*%S+%s+(.+)$"))
        else readLive(GetTime()); describeClimate() end
    elseif (cmd=="test" and kinds[third]=="dew") or (cmd=="wetter" and kinds[arg]=="dew") then
        say("Humidity is climate information only. Use /skycoat climate for details or test rain to see water.")
    elseif cmd=="test" and (#words==3 or #words==4) then
        local m,k=timeArgument(arg),kinds[third]
        local n,power=intensityArgument(k,argumentAliases[words[4]] or words[4] or "leicht")
        if not m or not k or (not n and power~=0) or (not hasLevel(k) and k~="misc" and k~="frost" and words[4]) then help(); return end
        local selection=R.mode=="test" and R.manual or nil
        manual(input,m,k,hasLevel(k) and n or nil,selection and selection.thermal,false,selection and selection.place,
            selection and selection.zoneAmbient,selection and selection.humidityOverride,power)
    elseif (cmd=="zeit" or cmd=="wetter" or cmd=="staerke" or cmd=="temperatur" or cmd=="feuchte") and #words==2 then
        local m,k,n,_,_,thermal,place,base,humidity,power=currentSelection()
        if cmd=="zeit" then m=timeArgument(arg)
        elseif cmd=="wetter" then power=nil; k=kinds[arg]; n=hasLevel(k) and (n or 1) or nil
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
            n,power=intensityArgument(k,arg)
        end
        if not m or not k or (hasLevel(k) and not n and power~=0) then help(); return end
        manual(input,m,k,n,thermal,cmd=="temperatur" or cmd=="feuchte" or cmd=="zeit",cmd~="temperatur" and place or nil,base,humidity,power)
    elseif cmd=="setup" and #words==1 then
        if panel~="shown" and panel~="suspended" then panel="repeat" end
        openRequestedPanel()
        if R.combat or (InCombatLockdown and InCombatLockdown()) then say("Setup will open after combat.") end
    elseif (cmd=="effekt" or cmd=="optionen") and #words==1 then
        requestOptions()
        if R.combat or (InCombatLockdown and InCombatLockdown()) then say("Settings will open after combat.") end
    elseif cmd=="symbol" and #words==2 and (arg=="an" or arg=="aus") then
        db.minimapIcon=arg=="an"
        A.updateMinimapButton(SkycoatDB,requestOptions)
        refresh()
    elseif cmd=="effekt" and #words==2 and (effectLevels[arg] or levels[arg]) then
        setEffect(effectLevels[arg] or levels[arg])
        -- Finish the controller's settings callback before resolving
        -- native frames or exchanging the two prepared focus layouts.
        if A.gamepadInterface() then wakeDriver() else refresh() end
        say("Effect intensity "..A.effectProfileNames[db.effekt]..".")
    elseif (cmd=="aus" or cmd=="an") and #words==1 then
        db.enabled=cmd=="an"; invalidateProfiles(); refresh(); say("Skycoat "..(db.enabled and "on" or "off")..".")
    elseif cmd=="modul" and #words==3 and A.moduleNames[arg] and (third=="an" or third=="aus") then
        db[arg]=third=="an"
        for key in pairs(A.weatherTargets) do
            local setting = A.moduleSettingKey(key)
            if setting == arg then
                profileDirty[key] = profileDirty[key] or true
                if not db[setting] then profiles:unbind(key) end
            end
        end
        refresh(); say(A.moduleNames[arg].." "..(db[arg] and "on" or "off")..".")
    elseif cmd=="bewegung" and #words==2 and (arg=="weniger" or arg=="normal") then
        db.reduced=arg=="weniger"; refresh(); say("Motion "..(db.reduced and "reduced" or "normal")..".")
    elseif cmd=="fractures" and #words==2 and (arg=="an" or arg=="aus") then
        db.fractures=arg=="an"
        refresh()
        say("Material fractures "..(db.fractures and "on" or "off")..".")
    elseif cmd=="blitz" and #words==2 and (arg=="an" or arg=="aus") then
        db.blitz=arg=="an"; refresh(); say("Lightning reflections "..(db.blitz and "on" or "off")..".")
    elseif cmd=="seed" and #words==2 then
        local n=tonumber(arg)
        if arg~="zufall" and arg~="fest" and not (A.finite(n) and n==math.floor(n) and n>=1 and n<=2147483646) then
            say("Seed must be an integer from 1 to 2147483646, fixed, or random."); return
        end
        db.seedRandom=arg=="zufall"
        if n then db.seed=n end
        if R.mode~="live" then activate(R.mode) end
        say(db.seedRandom and "A new seed is chosen each time a demo starts." or ("Fixed seed "..db.seed.."."))
    elseif cmd=="messen" and (not arg or (#words==2 and (levels[arg] or arg=="auto" or arg=="manual" or arg=="reset"))) then
        readLive(GetTime())
        if arg then
            if R.mode~="live" then say("Switch to /skycoat live before changing weather references."); return end
            if not R.live.source then say("Wait for rain, snow or a sandstorm."); return end
            if type(db.calibration)~="table" then db.calibration={} end
            local ref=db.calibration[R.live.clientKind]
            if arg=="reset" then
                db.calibration[R.live.clientKind]=nil
                say("Cleared references for "..label(R.live.clientKind)..".")
            elseif arg=="auto" or arg=="manual" then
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
    elseif cmd=="inspect" and #words==1 then A.inspectFrame(say)
    elseif cmd=="doctor" and #words<=2 then
        local time=R.mode~="live" and A.preview.presentationTime(R,GetTime())
        local _,kind,level,gain,_,_,_,_,power=sceneAt(time)
        A.doctor(say,words[2],kind,power or A.levelPower(level)*(gain or 1))
    elseif cmd=="status" then status()
    elseif not A.integrationCommand(cmd,say) then help() end
end


function A.runOptionCommand(input)
    command(input)
    if ready then A.refreshOptions() end
end
SlashCmdList.SKYCOAT=A.runOptionCommand
