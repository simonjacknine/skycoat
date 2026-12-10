local addonName, A = ...
local driver=CreateFrame("Frame")
local R={mode="live", live={}, manual={minute=1170,kind="rain",level=2}, light={}, surfaces={}, edges={},
    events=0, nextDraw=0, nextBind=0, nextRead=0, play=0, modelPlay=0, scenePlay=0, ticks=0, nonce=0, brushPointer={}}
A.runtime=R
local db,ready,weatherEvent,nextLoaded
local targetAbsent=false
local function readTargetPresence()
    -- A private or unavailable answer leaves normal visibility checks in charge.
    local ok,exists=pcall(UnitExists,"target")
    targetAbsent=ok and not (issecretvalue and issecretvalue(exists)) and not exists
end
local function targetOwner()
    if not UnitGUID or InCombatLockdown and InCombatLockdown() then return end
    local ok,guid=pcall(UnitGUID,"target")
    if ok and not (issecretvalue and issecretvalue(guid)) and type(guid)=="string" then return guid end
end
local function say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffdfb780Skycoat|r  "..msg) end
local function newSeed()
    R.nonce=R.nonce+1
    local stamp=type(GetServerTime)=="function" and GetServerTime() or 8159
    return A.hash(stamp,math.floor(GetTime()*100)+R.nonce)
end

-- Queue each interval with its original inputs when its steps exceed the frame budget.
local first,last,freeEntry
function A.liveWorkPending() return first~=nil and R.simulationRate~=0 end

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
    local locked=R.combat or (InCombatLockdown and InCombatLockdown())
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
local function integrate(input,dt,materialOnly)
    A.advance(R.real,input.minute,input.kind,input.level,1,dt,input.day,input.thermal or "unlocated",input.ambient,materialOnly)
end
local function drainPending(now)
    -- Login callbacks share the restored frame. Show its saved state before
    -- advancing the backlog on the first new frame, as on uninterrupted play.
    if not A.liveWorkPending() or R.restoredAt==now then return end
    R.restoredAt=nil
    beginBudget(now)
    while first and modelTimeLeft() do
        local entry=first
        integrate(entry,entry.dt,entry.materialOnly)
        modelSteps=modelSteps+1
        entry.steps=entry.steps-1
        if entry.steps==0 then
            first=entry.next
            if not first then last=nil end
            entry.next,freeEntry=freeEntry,entry
        end
    end
end
local function queueLive(input,steps,dt,materialOnly)
    local entry=freeEntry
    if entry then freeEntry=entry.next else entry={profile={}} end
    entry.next=nil
    entry.steps,entry.dt,entry.kind,entry.level=steps,dt,input.kind,input.level
    entry.materialOnly=materialOnly
    entry.minute,entry.day,entry.thermal=input.minute,input.day,input.thermal
    local ambient=input.ambient
    if ambient then entry.profile.humidity,entry.profile.sand=ambient.humidity,ambient.sand end
    entry.ambient=ambient and entry.profile or nil
    if last then last.next=entry else first=entry end
    last=entry
end
local function liveClock(now)
    return R.clockBase+(now-R.clockAt)*R.effectRate
end
local function liveMotion(now)
    local elapsed=math.max(0,now-(R.realMotionAt or now))
    R.realMotionAt=now
    if elapsed>0 and R.effectRate>0 then A.advanceMotion(R.real,elapsed*R.effectRate) end
end
function A.refreshMotion(now)
    if R.mode=="live" then return liveMotion(now) end
    local elapsed=math.max(0,now-(R.motionAt or now))
    R.motionAt=now
    if R.mode=="loop" then
        if elapsed>0 and R.effectRate>0 then R.sim.frozenAir=nil end
        R.sim.flow=A.loopPhase(A.effectClock(now))
    elseif elapsed<=2 and elapsed>0 and R.effectRate>0 then
        A.advanceMotion(R.sim,elapsed*R.effectRate)
    end
end
function A.effectClock(now)
    if R.mode=="live" then return liveClock(now) end
    if R.previewAsleep then return R.play end
    return R.play+math.max(0,now-R.playAt)*R.effectRate
end

local function runLiveSteps(now,steps,dt,materialOnly)
    beginBudget(now)
    while steps>0 and not first and modelTimeLeft() do
        integrate(R.live,dt,materialOnly)
        modelSteps=modelSteps+1
        steps=steps-1
    end
    if steps>0 then
        -- Flights that are visible now must sample the entire wall interval.
        -- A later CPU slice or slider change only gets the material still due.
        if not materialOnly then A.advanceMotion(R.real,steps*dt) end
        queueLive(R.live,steps,dt,true)
    end
end

-- Count hundredths of the ordinary live steps. Carry their actual duration
-- too, since paints, weather events and reduced motion can have different spacing.
local liveCredit,liveRemainder=0,0
local function flushLiveRemainder(now)
    if liveRemainder>0 then runLiveSteps(now,1,liveRemainder,true) end
    liveCredit,liveRemainder=0,0
end
local function advanceReal(now)
    local previous=R.realAt or now
    local elapsed=now-previous
    R.realAt=now
    if first then drainPending(now) end
    if not R.live.kind or elapsed<=0 then return end
    local coupled=R.simulationRate==1 and R.effectRate==1 and (R.realMotionAt or previous)==previous
    if coupled then R.realMotionAt=now else liveMotion(now) end
    if R.simulationRate==0 then return end
    local steps=R.targetIdle and 1 or math.min(80,math.ceil(elapsed/.4))
    local dt=elapsed/steps
    if R.simulationRate==1 then return runLiveSteps(now,steps,dt,not coupled or nil) end
    local duration=liveRemainder+elapsed*R.simulationRate
    if R.targetIdle then
        -- Only the state on the next wake-up will be visible.
        liveCredit,liveRemainder=0,0
        runLiveSteps(now,1,duration,true)
    else
        local credit=liveCredit+steps*db.simulationSpeed
        local due=math.floor(credit/100)
        liveCredit=credit%100
        if due>0 then
            liveRemainder=dt*liveCredit/100
            due=math.min(80,due)
            runLiveSteps(now,due,(duration-liveRemainder)/due,true)
        else
            liveRemainder=duration
        end
    end
end

local function readClimate(now,canContinue)
    local thermal,place,source,ambient,pending=A.readZoneClimate(canContinue)
    local l=R.live
    if not pending then
        l.zoneThermal,l.zoneAmbient=thermal,ambient
        l.place,l.climateSource=place,source
    end
    thermal,ambient=l.zoneThermal,l.zoneAmbient
    if l.indoors then
        thermal=math.max(20,thermal or 0)
        ambient=nil
    end
    if thermal~=l.thermal or ambient~=l.ambient then
        advanceReal(now)
        flushLiveRemainder(now)
        l.thermal,l.ambient=thermal,ambient
    end
    R.climatePending=pending
end
local function readLive(now,canContinue)
    advanceReal(now)
    local l=R.live
    local minute,day=A.readTime()
    local kind,level,id,raw=A.readWeather(db.calibration)
    l.clientKind,l.clientLevel=kind,level
    l.indoors=A.readIndoors(l.indoors)
    if l.indoors then kind,level="indoors",nil end
    if kind~=l.kind or level~=l.level or minute~=l.minute or day~=l.day then flushLiveRemainder(now) end
    l.minute,l.day=minute,day
    l.kind,l.level,l.id,l.raw=kind,level,id,raw
    readClimate(now,canContinue)
    -- Even an episode with no elapsed time changes the seeded site sequence.
    if R.simulationRate>0 or not R.real.kind then
        if not last then
            if R.real.kind~=l.kind then integrate(l,0) end
        elseif last.kind~=l.kind then queueLive(l,1,0) end
    end
    R.nextRead=now+4
end

local function savePending()
    if not first then return end
    local entries={}
    local entry=first
    while entry do
        local ambient=entry.ambient
        entries[#entries+1]={steps=entry.steps,dt=entry.dt,kind=entry.kind,level=entry.level,
            minute=entry.minute,day=entry.day,thermal=entry.thermal,materialOnly=entry.materialOnly,
            ambient=ambient and {humidity=ambient.humidity,sand=ambient.sand}}
        entry=entry.next
    end
    return {version=1,entries=entries}
end
local function restorePending(data)
    if type(data)~="table" or data.version~=1 or type(data.entries)~="table" then return end
    for _,entry in ipairs(data.entries) do
        if type(entry)~="table" or not A.weatherNames[entry.kind]
            or not A.finite(entry.steps) or entry.steps~=math.floor(entry.steps) or entry.steps<1 or entry.steps>80
            or not A.finite(entry.dt) or entry.dt<0
            or (entry.minute~=nil and not A.finite(entry.minute))
            or (entry.level~=nil and not A.finite(entry.level))
            or (entry.day~=nil and type(entry.day)~="boolean")
            or (entry.materialOnly~=nil and type(entry.materialOnly)~="boolean")
            or (entry.thermal~=nil and not A.finite(entry.thermal))
            or (entry.ambient~=nil and type(entry.ambient)~="table") then return end
    end
    for _,entry in ipairs(data.entries) do
        -- Older saves could defer motion together with material. Consume their
        -- outstanding effect time once before the first restored presentation.
        if not entry.materialOnly then A.advanceMotion(R.real,entry.steps*entry.dt) end
        queueLive(entry,entry.steps,entry.dt,true)
    end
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

local simulationSpeeds={demo=3,schmelze=3,lang=1.5}
local function simulation(now)
    if R.mode=="live" then advanceReal(now); return R.real end
    local elapsed=math.max(0,now-R.playAt)
    R.playAt=now
    -- Loading screens or a sleeping client can return minutes in a single frame.
    -- The analytic loop is seekable. Other demos resume at the suspended tick.
    if elapsed>2 and R.mode~="loop" then elapsed=0 end
    local previousScene,previousModel=R.scenePlay,R.modelPlay
    A.refreshMotion(now)
    R.scenePlay=R.scenePlay+elapsed
    R.play=R.play+elapsed*R.effectRate
    local rate=R.mode=="test" and R.manual.simulationRate or R.simulationRate
    R.modelPlay=R.modelPlay+elapsed*rate
    local finish=math.floor(R.modelPlay*20+.000001)
    if R.mode=="loop" then
        -- The loop can sample the material directly at the destination time.
        local sampled=R.sim.loopSampledAt
        if not sampled or finish>R.ticks or (rate==1 or R.sim.loopRefill) and R.modelPlay~=sampled then
            A.sampleLoop(R.sim,R.modelPlay,R.modelPlay-(sampled or 0),R.play)
            R.sim.loopSampledAt=R.modelPlay
        elseif rate==0 then
            R.sim.loopMotionSampledAt=R.play
        end
        R.sim.flow=A.loopPhase(R.play)
        R.ticks=finish
        return R.sim
    end
    -- Sample scripted weather at a fixed 20 Hz in simulation time.
    local sceneSpeed=simulationSpeeds[R.mode] or 1
    local dt=sceneSpeed/20
    for i=R.ticks+1,finish do
        local sample=(i-.5)/20
        if R.mode=="demo" then sample=previousScene+(sample-previousModel)/rate end
        local minute,kind,level,gain,day,thermal,_,ambient=sceneAt(sample)
        A.advance(R.sim,minute,kind,level,gain,dt,day,thermal,ambient,true)
    end
    R.ticks=finish
    return R.sim
end

local function suspendPreview(now)
    if R.mode~="live" and not R.previewAsleep then
        simulation(now)
        R.previewAsleep=true
    end
    R.playAt,R.motionAt=now,now
end

local profiles = A.profileRenderer
local profileDirty, profileEnabled = {}, {}
local function syncProfile(key)
    local enabled = db.enabled and db[A.moduleSettingKey(key)] ~= false
    if profileDirty[key] or profileEnabled[key] ~= enabled then
        profileDirty[key], profileEnabled[key] = nil, enabled
        return profiles:bind(key, enabled)
    end
    return false
end

local function clearProfiles()
    profiles:clear()
    for key in pairs(profileEnabled) do
        profileEnabled[key] = nil
        profileDirty[key] = true
    end
end

local function invalidateProfiles()
    for key in pairs(A.weatherTargets) do profileDirty[key] = true end
end

local function hidden()
    if not db.enabled then return true end
    for _,key in ipairs(A.moduleKeys) do
        if R.edges[key] and db[key] and (key~="target" or not targetAbsent)
            and (not A.optionalModules[key] or nextLoaded) then return false end
    end
    for key in pairs(A.weatherTargets) do
        if not R.edges[key] and db[A.moduleSettingKey(key)] ~= false and A.hasWeatherProfile(key) then return false end
    end
    return true
end

local function clearBrush()
    R.pointer=nil
    if R.brushPending then
        for _,edge in pairs(R.edges) do edge:clearBrush() end
        R.brushPending=nil
    end
end

local hiddenSources={}
local function layerVisible(layer,locked,tick)
    if locked and layer.retryInCombat then layer.active=true end
    layer.retryInCombat=nil
    if not layer.active then return false end
    if db[A.moduleSettingKey(layer.key)] and A.sourceVisibleAt(layer,tick) then return true end
    if not locked then hiddenSources[layer.key]=true end
    layer:hide()
    layer.retryInCombat=locked or nil
    return false
end


local nativeGeometry={
    tracker={A.newEdgeScratch(),A.newEdgeScratch()},
    target={A.newEdgeScratch(),A.newEdgeScratch()},
}
local function bindKey(key,ui)
    local changedLayout=false
    local surface,edge=R.surfaces[key],R.edges[key]
    if A.weatherTargets[key] then
        if edge.active then edge:hide() end
        edge.retryInCombat = nil
        if surface and surface.active then surface:hide() end
        if surface then surface.retryInCombat = nil end
        return syncProfile(key)
    end
    local edgeWasActive=edge.active
    local host,art,arcs,clip
    if surface then
        if db[key] and not ui[key] then
            host,art,arcs,clip=A.findSurface(key,ui)
        end
        local changed=not surface.active or art~=surface.art or arcs~=surface.openArcs or (art and
            (surface.w~=art:GetWidth() or surface.h~=art:GetHeight() or art:GetAtlas()~=surface.atlas))
        local wasActive=surface.active
        local bound=surface:bind(host,art,arcs,clip)
        if wasActive~=surface.active or bound and (changed or not surface.drawnState) then changedLayout=true end
    end
    local wanted=db[A.moduleSettingKey(key)] and (key~="target" or not targetAbsent)
    local buffers=nativeGeometry[key]
    local work=buffers and (edge.geom==buffers[1].geometry and buffers[2] or buffers[1])
    local geometry=wanted and A.resolveEdges(key,host,art,clip and clip.open or arcs,ui,nil,work) or nil
    if key=="target" and not geometry and R.targetStandby then
        local ok,visible
        if wanted then ok,visible=pcall(A.targetStandbyVisible) end
        if ok and visible then
            geometry=R.targetStandby
        elseif not A.sameEdges(edge.geom,R.targetStandby) then
            edge:bind(R.targetStandby)
        end
    end
    if edge:bind(geometry) then
        if A.lazyRunoff[key] and #edge.routes>0 then
            A.wakeRunoff(R.real,key)
            A.wakeRunoff(R.sim,key)
        end
        R.pointer=nil
        if R.brushPending then edge:clearBrush() end
        changedLayout=true
    end
    changedLayout=changedLayout or edgeWasActive~=edge.active
    if changedLayout and A.countBenchmark then A.countBenchmark("Changed layouts",1) end
    return changedLayout
end

-- Sources which also appear in another edge's collision tests. Keep both
-- footprints when a control moves, including controls on disabled modules.
-- Retired slots need only their coordinates. The active UI snapshot owns the
-- actual frames, so an old identity can disappear while its box is compared.
local weakBoundFrame={__mode="v"}
local function trimBounds(boxes,used)
    for i=#boxes,used+1,-1 do
        boxes[i].frame=nil
        boxes[i]=nil
    end
end
local function addBound(boxes,frame)
    if not frame then return true end
    if frame.IsForbidden and frame:IsForbidden() then return false end
    local shown=frame:IsVisible()
    if issecretvalue and issecretvalue(shown) then return false end
    if not shown then return true end
    local alpha=frame.GetEffectiveAlpha and frame:GetEffectiveAlpha() or frame:GetAlpha()
    if not A.finite(alpha) then return false end
    if alpha<=.002 then return true end
    local index=boxes.used+1
    local box=boxes.pool[index]
    if not box then box=setmetatable({},weakBoundFrame); boxes.pool[index]=box end
    if not A.edgeBox(frame,UIParent,2,nil,nil,nil,box) then return false end
    box.frame=frame
    boxes[index],boxes.used=box,index
    return true
end
local function trackerBounds(boxes,...)
    for i=1,select("#",...) do
        local module=select(i,...)
        if module.Header and (not addBound(boxes,module.Header) or not addBound(boxes,module.ContentsFrame)) then return false end
    end
    return true
end
local function blockerBounds(ui,key,boxes)
    boxes.used=0
    if key=="minimap" then
        if not addBound(boxes,MinimapBackdrop) then return end
    elseif key=="tracker" and ObjectiveTrackerFrame then
        if not addBound(boxes,ObjectiveTrackerFrame.Header) then return end
        if not trackerBounds(boxes,ObjectiveTrackerFrame:GetChildren()) then return end
    elseif key=="player" then
        if not addBound(boxes,PlayerFrame) or not addBound(boxes,PlayerCastingBarFrame) or not addBound(boxes,BuffFrame) or not addBound(boxes,DebuffFrame)
            or not addBound(boxes,TalkingHeadFrame) or not addBound(boxes,BossBanner) then return end
    elseif key=="target" then
        if not addBound(boxes,TargetFrame) then return end
    elseif A.actionBarNames[key] then
        if not addBound(boxes,_G[A.actionBarNames[key]]) then return end
    elseif key=="xp" then
        if not addBound(boxes,MainStatusTrackingBarContainer) or not addBound(boxes,SecondaryStatusTrackingBarContainer) then return end
    end
    local entry=ui[key]
    if entry then
        for _,frame in ipairs(entry.obstacles) do
            if not addBound(boxes,frame) then return end
        end
    end
    trimBounds(boxes,boxes.used)
    return boxes
end

local function sameBounds(a,b)
    if not a or not b then return a==b end
    if #a~=#b then return false end
    for i,box in ipairs(a) do
        local other=b[i]
        if box.frame~=other.frame or box.left~=other.left or box.bottom~=other.bottom
            or box.right~=other.right or box.top~=other.top then return false end
    end
    return true
end

local function intersects(box,obstacles)
    if not obstacles or not box then return true end
    for _,other in ipairs(obstacles) do
        if box.left<=other.right and other.left<=box.right and
            box.bottom<=other.top and other.bottom<=box.top then return true end
    end
    return false
end

local queryBox={}
local function affectedBy(key,previous,current)
    local edge=R.edges[key]
    local geometry=edge.geom or (key=="target" and R.targetStandby)
    if not geometry then return R.surfaces[key] or not previous or not current end
    local pad=(A.effectProfiles[3].reach+3)*geometry.scale
    local ok,box=pcall(A.edgeBox,geometry.anchor,UIParent,pad,nil,nil,nil,queryBox)
    return not ok or intersects(box,previous) or intersects(box,current)
end

local single,barKeys,boundsByKey={},{},{}
R.blockerBounds={}
for _,key in ipairs(A.edgeKeys) do
    boundsByKey[key]={{pool={}},{pool={}}}
    single[key]={[key]=true}
    if A.actionBarNames[key] or A.actionCaps[key] then barKeys[key]=true end
end
local polls,repairs,lastSignal,dirtyKeys,fastKeys={},{},{},{},{}
local function clearKeys(t)
    for k in pairs(t) do t[k]=nil end
end
local pollCursor,pollTurn=1,false
local function pendingLayout()
    return R.dirtyKeys or next(repairs) or next(polls)
end
local function resetLayout(now)
    clearKeys(polls); clearKeys(repairs); clearKeys(lastSignal); clearKeys(dirtyKeys)
    pollTurn=false
    R.dirtyKeys,R.layoutBatch=nil,nil
    R.nextBind=now+.55
end

local function updateBounds(ui,key)
    local pair=boundsByKey[key]
    local out=R.blockerBounds[key]==pair[1] and pair[2] or pair[1]
    local ok,boxes=pcall(blockerBounds,ui,key,out)
    if not ok or not boxes then
        trimBounds(out,0)
        boxes=nil
    end
    R.blockerBounds[key]=boxes
    return R.blockerBounds[key]
end
local function updateStandby(ui)
    R.targetStandby=db.target and not A.weatherTargets.target and not ui.target and TargetFrame and A.resolveEdges("target",nil,nil,nil,ui,true) or nil
end
local function hideKey(key)
    local edge,surface=R.edges[key],R.surfaces[key]
    edge:hide()
    edge.retryInCombat=nil
    if surface then surface:hide(); surface.retryInCombat=nil end
end
local function invalidateNeighbours(key,old,current,queue)
    for _,other in ipairs(A.edgeKeys) do
        if other~=key and db[A.moduleSettingKey(other)] and affectedBy(other,old,current) then
            -- Hide stale clipping until this neighbour gets its build slot.
            hideKey(other)
            if other=="target" then
                R.targetStandby=nil
                if queue then polls.target=true end
            elseif queue then repairs[other]=true end
        end
    end
end
local function bindingSnapshot()
    A.syncMinimapButtonSize()
    R.uiSnapshot=A.inspectUI(nil,R.uiSnapshot)
    for _,key in ipairs(A.edgeKeys) do updateBounds(R.uiSnapshot,key) end
    return R.uiSnapshot
end
local function refreshBindings(now)
    resetLayout(now)
    local ui=bindingSnapshot()
    updateStandby(ui)
    for _,key in ipairs(A.edgeKeys) do bindKey(key,ui) end
end

local function inspectSource(key,signalled)
    if key=="minimap" then A.syncMinimapButtonSize() end
    local ui=A.inspectUI(single[key],R.uiSnapshot)
    local old=R.blockerBounds[key]
    local current=updateBounds(ui,key)
    if not sameBounds(old,current) or signalled and not current then
        invalidateNeighbours(key,old,current,true)
    end
    if key=="target" then
        if targetAbsent then
            if ui.target then R.targetStandby=nil; return false end
            if R.targetStandby and not signalled then return false end
        end
        updateStandby(ui)
        repairs.target=true
        return false
    end
    return bindKey(key,ui)
end

local globalLayout={keys={}}
local function startGlobalLayout(now,rescaled)
    invalidateProfiles()
    resetLayout(now)
    A.syncMinimapButtonSize()
    R.uiSnapshot=R.uiSnapshot or {}
    local keys=globalLayout.keys
    local active=0
    for _,key in ipairs(A.edgeKeys) do
        if R.edges[key].active then active=active+1; keys[active]=key end
    end
    for _,key in ipairs(A.edgeKeys) do
        if not R.edges[key].active then active=active+1; keys[active]=key end
        if rescaled then hideKey(key) end
    end
    if rescaled then R.targetStandby=nil end
    globalLayout.scan,globalLayout.index,globalLayout.compare=1,0,not rescaled
    R.layoutBatch=globalLayout
end

-- Collect one complete collision snapshot before binding any of its edges.
-- Native and third-party scans can take different amounts of time per key.
local function scanGlobalLayout(batch)
    while batch.scan<=#A.edgeKeys do
        if not timeLeft() then return false end
        local key=A.edgeKeys[batch.scan]
        A.inspectUI(single[key],R.uiSnapshot)
        local old=R.blockerBounds[key]
        local current=updateBounds(R.uiSnapshot,key)
        if batch.compare and not sameBounds(old,current) then
            hideKey(key)
            invalidateNeighbours(key,old,current,false)
        end
        batch.scan=batch.scan+1
    end
    if R.uiSnapshot.target then R.targetStandby=nil end
    return true
end

local function queueFallback(now)
    R.nextBind=now+.55
    if next(polls) then return end
    -- Tracker contents and adapter-owned frames can change
    -- without an event. Rotate the other targets through the same queue.
    local fast=A.uiAdapterKeys(fastKeys)
    fast.tracker=true
    for key in pairs(fast) do if not A.weatherTargets[key] then polls[key]=true end end
    -- Keep the inspection interval of each legacy target stable as more targets
    -- migrate. A prepared slot consumes its turn without probing UI geometry.
    for i=1,math.min(3,#A.edgeKeys) do
        local key=A.edgeKeys[pollCursor]
        pollCursor=pollCursor%#A.edgeKeys+1
        if not A.weatherTargets[key] and not fast[key] and (key~="target" or not targetAbsent) then
            polls[key]=true
        end
    end
end

local function moved(g)
    local x,y=g.anchor:GetCenter()
    return not A.finite(x) or not A.finite(y) or x*g.scale~=g.screenX or y*g.scale~=g.screenY
end
local function dormantOwner(key,edge)
    local frame=edge.geom and edge.geom.owner
    if key=="player" then frame=PlayerFrame
    elseif key=="target" then frame=TargetFrame
    elseif A.actionBarNames[key] then frame=_G[A.actionBarNames[key]]
    elseif A.actionCaps[key] then frame=MainActionBar and MainActionBar.EndCaps and MainActionBar.EndCaps[A.actionCaps[key]]
    end
    if frame and A.edgeVisible(frame) then return frame,frame:GetCenter() end
    return false
end
local dormant={}
local function probeAnchors(now)
    R.nextLayoutCheck=now+.20
    for key,edge in pairs(R.edges) do
        if edge.active then
            hiddenSources[key]=nil
            local ok,changed=pcall(moved,edge.geom)
            if not ok or changed or edge:needsLayout() then polls[key]=true end
        elseif not A.weatherTargets[key] and (key~="target" or not targetAbsent) then
            local ok,frame,x,y=pcall(dormantOwner,key,edge)
            if not ok or not A.finite(x) or not A.finite(y) then frame,x,y=false,nil,nil end
            local previous=dormant[key]
            if not previous or frame~=previous.frame or x~=previous.x or y~=previous.y then
                local entry=previous or {}
                entry.frame,entry.x,entry.y=frame,x,y
                dormant[key]=entry
                if previous or frame then polls[key]=true end
            elseif frame and hiddenSources[key] then polls[key]=true end
            if frame then hiddenSources[key]=nil end
        end
    end
end

local function advanceOneLayout(now)
    local batch=R.layoutBatch
    if batch then
        if batch.scan<=#A.edgeKeys and (not scanGlobalLayout(batch) or not timeLeft()) then return end
        local index=batch.index
        batch.index=index+1
        if index==0 then updateStandby(R.uiSnapshot); return false end
        if index==#batch.keys then R.layoutBatch=nil; R.nextBind=now+.55 end
        return bindKey(batch.keys[index],R.uiSnapshot)
    end
    local key=next(repairs)
    if key then repairs[key]=nil; return bindKey(key,R.uiSnapshot) end
    local poll=next(polls)
    if R.dirtyKeys and (not poll or not pollTurn) then
        local first,earliest
        for source,due in pairs(R.dirtyKeys) do
            if due<=now and (not earliest or due<earliest) then first,earliest=source,due end
        end
        if first then
            R.dirtyKeys[first]=nil
            if not next(R.dirtyKeys) then R.dirtyKeys=nil end
            polls[first]=nil
            lastSignal[first]=now
            pollTurn=poll~=nil
            return inspectSource(first,true)
        end
    end
    -- A moving provider can signal every frame. Alternate with queued polls
    -- so controls which do not send layout events still get checked.
    if poll then polls[poll]=nil; pollTurn=false; return inspectSource(poll) end
end

local function advanceLayout(now)
    local changed=false
    -- Even a quick first query does not predict the cost of the next provider.
    for slot=1,2 do
        if not timeLeft() then break end
        local result=advanceOneLayout(now)
        if result==nil then break end
        changed=changed or result
    end
    return changed
end

-- The phase follows the visible material, including residual deposits after
-- a weather change. Every layer samples the same state before it draws.
local phaseChannels={"snow","wet","ice","frost","dust","rain","fall","blow","mist","dew","glow",
    "steam","condensation","drift","runoffActive","sandImpact","charge","wind","light"}
local amounts={}
R.effectPhases={}
local function observeWeather(s,light)
    local changed=false
    for _,key in ipairs(phaseChannels) do
        local amount=key=="light" and light.power or s[key] or 0
        local value=math.floor(amount*1024+.5)
        local old=amounts[key] or 0
        if old~=value or not R.effectPhases[key] then
            amounts[key]=value
            R.effectPhases[key]=value==0 and "inactive" or value>old and "building" or "decaying"
            changed=true
        elseif value~=0 and R.effectPhases[key]~="stable" then
            R.effectPhases[key]="stable"
        end
    end
    return changed
end

local function hideLayers(layers,locked)
    for _,layer in pairs(layers) do
        layer.retryInCombat=locked and (layer.active or layer.retryInCombat) or nil
        layer:hide()
    end
end

local renderPlan={}
local function syncDirtyProfiles()
    for key in pairs(profileDirty) do syncProfile(key) end
end

local function sampleProfiles(now)
    local state = simulation(now)
    local subscribed = profiles:hasSubscribers()
    if subscribed then
        profiles:update(state, now, A.effectClock(now), true, R.effectRate > 0 and not db.reduced)
    end
    R.paused = not subscribed
    R.nextDraw = now + (subscribed and (db.reduced and .16 or R.mode == "live" and .10 or .05) or .25)
    R.nextModelAt = R.nextDraw
end

local function refreshProfileMode(now)
    local only = true
    for _, key in ipairs(A.edgeKeys) do
        local setting = A.moduleSettingKey(key)
        if db[setting] and not A.weatherTargets[key] and (not A.optionalModules[setting] or nextLoaded) then
            only = false
            break
        end
    end
    if only and not R.profileOnly then
        hideLayers(R.edges, false)
        hideLayers(R.surfaces, false)
        clearBrush()
        resetLayout(now)
        invalidateProfiles()
    end
    R.profileOnly = only
end

local function paint(now,force,touched,layoutNow,tick)
    if layoutNow==nil then layoutNow=force end
    local locked=R.combat or (InCombatLockdown and InCombatLockdown())
    if hidden() then
        R.targetIdle=db.enabled and db.target and targetAbsent or nil
        if R.targetIdle and not A.weatherTargets.target and layoutNow and not locked and not (EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive()) then
            -- Prebind once outside lockdown so the first combat target can draw.
            updateStandby(bindingSnapshot())
            if R.targetStandby then R.edges.target:bind(R.targetStandby) end
        end
        clearBrush()
        clearProfiles()
        hideLayers(R.surfaces,locked)
        hideLayers(R.edges,locked)
        suspendPreview(now)
        R.paused=true
        return
    end
    if R.previewAsleep then
        R.playAt,R.motionAt,R.previewAsleep=now,now,nil
    end
    if R.targetIdle then
        if R.realAt~=now or now>=R.nextRead then readLive(now) end
        R.playAt,R.motionAt=now,now
        R.targetIdle=nil
    end
    local editing=EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive()
    if editing then
        R.layoutPending=true
        return
    end
    if R.profileOnly then
        if not locked and next(profileDirty) then syncDirtyProfiles() end
        sampleProfiles(now)
        return
    end
    -- Existing addon-owned layers keep following their anchors during combat.
    -- Rebuild layouts only outside lockdown; unit and bar geometry may be secret.
    if locked and not A.weatherTargets.target and R.targetStandby and db.target and not targetAbsent then
        R.edges.target:useTargetStandby(R.targetStandby)
    elseif not locked and layoutNow then
        refreshBindings(now)
    end
    local any=false
    for _,surface in pairs(R.surfaces) do
        if layerVisible(surface,locked,tick) then any=true; force=force or not surface.drawnState end
    end
    for _,edge in pairs(R.edges) do
        if layerVisible(edge,locked,tick) then
            any=true
            force=force or (not edge.drawnState and not edge.compassUnavailable)
            if db.wischen and (not edge.savedSwats or not db.reduced and not edge.particles) then
                edge:prepareBrush(not db.reduced)
            end
        end
    end
    if not any then
        clearBrush()
        sampleProfiles(now)
        return
    end
    R.paused=false
    local loop=R.mode=="loop"
    local sample=force or loop or now+.000001>=(R.nextModelAt or 0)
    local s
    if sample then s=simulation(now)
    else A.refreshMotion(now); s=R.mode=="live" and R.real or R.sim end
    if R.effectRate==0 then A.freezeFlightAir(s) end
    local minute,_,_,_,day=sceneAt(loop and R.play or R.mode=="demo" and R.scenePlay or R.modelPlay)
    local l=R.light
    local oldPower,oldX,oldY,oldR,oldG=l.power,l.x,l.y,l.r,l.g
    local clock=A.effectClock(now)
    if profiles:hasSubscribers() then
        profiles:update(s, now, clock, sample, R.effectRate > 0 and not db.reduced)
    end
    if loop or clock~=R.lightAt or not l.ready then
        A.mixLight(l,minute,day,not loop and (clock-(R.lightAt or clock)) or nil)
    end
    R.lightAt=clock
    local glowStep=math.floor((s.glow or 0)*1024+.5)
    local steaming=(s.steam or 0)>.0005
    local heatChanged=glowStep~=R.drawnGlow or steaming~=R.drawnSteam
    local coating=math.floor((s.condensation or 0)*1024+.5)
    local drift=math.floor((s.drift or 0)*1024+.5)
    if touched then R.brushPending=true end
    local brushDraw=R.brushPending
    if brushDraw then
        R.brushPending=nil
        for _,edge in pairs(R.edges) do
            if edge.active and edge:brushAnimating(clock) then R.brushPending=true; break end
        end
    end
    local dynamic=R.mode~="live" or s.snow+s.wet+s.dust+s.frost+s.mist+s.wind+s.dew+s.rain+s.fall+s.blow+(s.ice or 0)+(s.runoffActive or 0)>.0005
        or s.frostShards or steaming or heatChanged or coating~=R.drawnCoating or drift~=R.drawnDrift
        or (s.sandImpact or 0)>.0005 or brushDraw
    if A.hasRegisteredEdgeEffects then A.beginEffectPublication(s) end
    local lightChanging=l.power~=oldPower or l.x~=oldX or l.y~=oldY or l.r~=oldR or l.g~=oldG
    local changed=sample and observeWeather(s,l)
    local seam=loop and math.floor((clock+.000001)/5)~=renderPlan.cycle
    if loop then renderPlan.cycle=math.floor((clock+.000001)/5) end
    local invalid=force or touched or seam or R.hadDynamic and not dynamic
    R.hadDynamic=dynamic
    local due=A.planWeatherRender(renderPlan,s,R.edges,db,now,clock,R.simulationRate,R.effectRate,
        sample,invalid,brushDraw,lightChanging,loop)
    local lighting=lightChanging or renderPlan.lightPending or renderPlan.light
    local animated=dynamic or renderPlan.shimmerActive or lighting
    renderPlan.reflectionsOnly=s.kind=="clear" and not (invalid or dynamic or changed or lighting)
        and coating==0 and drift==0 and glowStep==0 and not s.brush
    if invalid or due and (animated or changed) and (not renderPlan.reflectionsOnly or renderPlan.shimmer) then
        for _,surface in pairs(R.surfaces) do
            if surface.active then surface:draw(s,l,db,clock,loop,true,renderPlan) end
        end
        for _,edge in pairs(R.edges) do
            if edge.active then edge:draw(s,l,db,clock,loop,true,renderPlan) end
        end
        if R.mode=="demo" and not locked and A.journeyStroke(s,R.scenePlay,R.edges,db.reduced,clock) then
            R.brushPending=true
        end
        R.drawnGlow,R.drawnSteam=glowStep,steaming
        R.drawnCoating,R.drawnDrift=coating,drift
    elseif A.hasRegisteredEdgeEffects then
        for _,edge in pairs(R.edges) do
            if edge.active then A.publishEdgeEffects(edge,s,db,clock,R.mode=="loop",now) end
        end
    end
    if A.hasRegisteredEdgeEffects then A.endEffectPublication() end
    R.lastPaintClock=clock
    if sample then
        local interval=dynamic and (db.reduced and .16 or R.mode=="live" and .10 or .05) or .24
        R.nextModelAt=now+interval
    end
    if renderPlan.reflectionsOnly and renderPlan.shimmerActive then
        R.nextDraw=math.min(renderPlan.softAt,R.nextModelAt)
    else
        R.nextDraw=animated and math.min(renderPlan.nextDue,R.nextModelAt) or R.nextModelAt
    end
    if loop and R.effectRate>0 then
        R.nextDraw=math.min(R.nextDraw,now+(5*(renderPlan.cycle+1)-clock)/R.effectRate)
    end
end

local refresh,requestOptions,openRequestedOptions,update
local sleepTimer,sleepDeadline
local function wakeDriver()
    if R.leavingWorld then return end
    if sleepTimer then sleepTimer:Cancel(); sleepTimer=nil end
    driver:SetScript("OnUpdate",update)
end
local function wakeFromTimer(timer)
    if not sleepTimer or (timer and sleepTimer~=timer) or (not timer and GetTime()+.000001<sleepDeadline) then return end
    sleepTimer=nil
    driver:SetScript("OnUpdate",update)
end
local function driverTimer(timer)
    if A.measureBenchmarkRoot then return A.measureBenchmarkRoot("Driver timer",wakeFromTimer,timer) end
    wakeFromTimer(timer)
end
local function runEffectsDue(now)
    local due=A.nextEdgeEffectDue and A.nextEdgeEffectDue()
    if due and due<=now then A.runDueEdgeEffects(now) end
end
local function sleepUntilDraw(now)
    if (not R.profileOnly and R.mode~="live" and R.effectRate~=0) or R.layoutPending or R.layoutBatch or R.climatePending or pendingLayout() or A.liveWorkPending()
        or not (C_Timer and C_Timer.NewTimer) or R.nextDraw-now<.024 then return end
    local s=R.real
    if not R.profileOnly and db.wischen and not R.paused and s.snow+s.wet+s.dust+s.fall+s.rain+s.blow+
        s.condensation+s.drift+(s.runoffActive or 0)>.0005 then return end
    local due=A.nextEdgeEffectDue and A.nextEdgeEffectDue()
    local delay=math.min(R.nextDraw,R.nextRead,profiles.nextDue,due or math.huge)-now
    if not R.combat and not R.profileOnly then delay=math.min(delay,(R.nextLayoutCheck or now)-now,R.nextBind-now) end
    if delay<.024 then return end
    -- One timer covers all effects. Leave a small lead for the first native
    -- OnUpdate after wake-up, including the next flight deadline.
    if delay<.12 then delay=delay-.006 end
    if sleepTimer then sleepTimer:Cancel() end
    sleepDeadline=now+delay
    sleepTimer=C_Timer.NewTimer(delay,driverTimer)
    driver:SetScript("OnUpdate",nil)
end
local function onUpdate()
    local now=GetTime()
    beginBudget(now)
    if first then drainPending(now) end
    if EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive() then
        R.layoutPending=true
        R.pointer=nil
        return
    end
    local locked=R.combat or (InCombatLockdown and InCombatLockdown())
    if R.profileOnly then
        if R.layoutPending and not locked then
            invalidateProfiles()
            R.layoutPending, R.scalePending = nil, nil
            A.updateMinimapButton(db,requestOptions)
            openRequestedOptions()
            if hidden() then refresh(false); return end
        end
        if not locked and next(profileDirty) then syncDirtyProfiles() end
        if R.climatePending and timeLeft() then readClimate(now,timeLeft) end
        if now + .000001 >= R.nextDraw then
            if now >= R.nextRead then readLive(now,timeLeft) end
            sampleProfiles(now)
        elseif now + .000001 >= profiles.nextDue then
            profiles:update(R.mode == "live" and R.real or R.sim, now, A.effectClock(now), false,
                R.effectRate > 0 and not db.reduced)
        end
        sleepUntilDraw(now)
        return
    end
    if R.layoutPending and timeLeft() then
        R.layoutPending=nil
        if not locked then A.updateMinimapButton(db,requestOptions) end
        if not hidden() and not locked then
            startGlobalLayout(now,R.scalePending)
            R.scalePending=nil
        else
            R.scalePending=nil
            refresh()
        end
        openRequestedOptions()
        if not R.layoutBatch then return end
    end
    if R.climatePending and timeLeft() then readClimate(now,timeLeft) end
    if not locked and next(profileDirty) then syncDirtyProfiles() end
    local changed,worked,polled
    if not locked and not R.layoutPending and (R.layoutBatch or pendingLayout() or now>=R.nextBind
        or now>=(R.nextLayoutCheck or 0)) and timeLeft() then
        polled=true
        if not R.layoutBatch and now>=R.nextBind then queueFallback(now) end
        if not R.layoutBatch and now>=(R.nextLayoutCheck or 0) and timeLeft() then probeAnchors(now) end
        if R.layoutBatch or pendingLayout() then
            worked=true
            changed=advanceLayout(now)
        end
    end
    R.visibilityTick=(R.visibilityTick or 0)+1
    local touched=not R.dirtyKeys and not R.layoutPending and not R.layoutBatch and db.wischen and A.pollBrush(R,db,now,R.visibilityTick)
    if not touched and not changed and now+.000001<R.nextDraw then
        local profileTick = now + .000001 >= profiles.nextDue
        if profileTick then
            profiles:update(R.mode == "live" and R.real or R.sim, now, A.effectClock(now), false,
                R.effectRate > 0 and not db.reduced)
        end
        runEffectsDue(now)
        if worked or polled or profileTick then sleepUntilDraw(now) end
        return
    end
    if now+.000001>=R.nextRead and now+.000001>=(R.nextModelAt or 0) then readLive(now,timeLeft) end
    paint(now,changed,touched,false,R.visibilityTick)
    runEffectsDue(now)
    if not hidden() then sleepUntilDraw(now) end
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
    local _,kind,level=sceneAt(R.mode=="demo" and R.scenePlay or R.modelPlay)
    return ("%s/%s/%s · seed %s · effect %s · motion %s · brush %s · snowfall lua · Skycoat %s")
        :format(R.mode,kind or "unknown",level or "-",state.seed or "-",db.effekt,
            db.reduced and "reduced" or "normal",db.wischen and "on" or "off",
            db.enabled and "on" or "off").." · speed "..db.effectSpeed.."% · simulation "..db.simulationSpeed.."%"
end

function A.deferLayoutRefresh()
    if R.targetIdle and targetAbsent then
        R.targetStandby=nil
        hideKey("target")
    end
    invalidateProfiles()
    R.layoutPending=true
    wakeDriver()
end
refresh=function(layoutNow)
    if sleepTimer then sleepTimer:Cancel(); sleepTimer=nil end
    local now=GetTime()
    refreshProfileMode(now)
    if R.layoutBatch then layoutNow=true end
    if hidden() or R.leavingWorld or R.combat or (InCombatLockdown and InCombatLockdown()) then resetLayout(now) end
    R.pointer=nil
    if R.leavingWorld or hidden() and not R.layoutPending then
        driver:SetScript("OnUpdate",nil)
    else
        driver:SetScript("OnUpdate",update)
    end
    if not R.leavingWorld then paint(now,true,nil,layoutNow) end
end

local optionsRequested=false
openRequestedOptions=function()
    if not optionsRequested or R.combat or (InCombatLockdown and InCombatLockdown()) then return end
    if EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive() then
        A.deferLayoutRefresh()
        return
    end
    if A.registerOptions(db) and A.openOptions() then
        optionsRequested=false
        db.effectSetupComplete=true
    end
end

requestOptions=function()
    optionsRequested=true
    openRequestedOptions()
end

local function requestLayout(keys,throttle,checkObstacles)
    if not ready or hidden() or R.leavingWorld or not next(keys) then return end
    local locked = R.combat or (InCombatLockdown and InCombatLockdown())
    local now = GetTime()
    local wake = false
    for key in pairs(keys) do
        if A.weatherTargets[key] and A.hasWeatherProfile(key) and db[A.moduleSettingKey(key)] ~= false then
            profileDirty[key] = true
            if locked then profiles:unbind(key) else wake = true end
        end
        if single[key] and not locked and not R.profileOnly and (not A.weatherTargets[key] or checkObstacles) then
            if not R.uiSnapshot then A.deferLayoutRefresh(); return end
            R.dirtyKeys = dirtyKeys
            local due = throttle and lastSignal[key] and math.max(now, lastSignal[key] + .16) or now
            dirtyKeys[key] = math.min(due, dirtyKeys[key] or due)
            wake = true
        end
    end
    if wake then wakeDriver() end
end
function A.wakeProfileDriver()
    if ready and not R.leavingWorld and not hidden() then wakeDriver() end
end
function A.profileClassChanged(id, enabled)
    if profiles:classChanged(id, enabled) then A.wakeProfileDriver() end
end
function A.weatherProfileChanged(key, membershipChanged)
    if not A.readableProfileValue(key) or type(key) ~= "string" then return end
    local pending = profileDirty[key]
    if not A.weatherTargets[key] then
        profiles:unbind(key)
        profileDirty[key], profileEnabled[key] = nil, nil
    else
        profileDirty[key] = true
    end
    if not ready or R.leavingWorld then return end
    if A.weatherTargets[key] and R.edges[key] then
        local edge, surface = R.edges[key], R.surfaces[key]
        if edge.active or edge.retryInCombat or surface and (surface.active or surface.retryInCombat) then hideKey(key) end
        if key == "target" then R.targetStandby = nil end
    end
    if hidden() then
        if sleepTimer or driver:GetScript("OnUpdate") then refresh(false) end
        return
    end
    if R.combat or (InCombatLockdown and InCombatLockdown()) then
        profiles:unbind(key)
        return
    end
    if membershipChanged then
        refreshProfileMode(GetTime())
        if single[key] then requestLayout(single[key]); return end
    end
    if not pending then wakeDriver() end
end
-- Optional artwork and UI integrations can depend on Skycoat and register
-- their fixed profiles without access to the addon's private namespace.
SkycoatWeatherProfiles = {
    RegisterTarget=A.registerWeatherTarget, RegisterProfile=A.registerWeatherProfile,
    RegisterActionBarPalette=A.registerActionBarPalette, RegisterClass=A.registerProfileClass, Invalidate=A.weatherProfileChanged,
}

function A.onUIAdapterChanged(keys)
    if R.targetIdle and targetAbsent and not R.leavingWorld then
        A.deferLayoutRefresh()
    else
        requestLayout(keys, nil, true)
    end
end

local function chooseEffect(level)
    db.effekt=level
    db.effectSetupComplete=true
    optionsRequested=false
    refresh(false)
    say("Effect intensity "..A.effectProfileNames[level]..".")
end

local function activate(mode)
    clearBrush()
    R.mode=mode; R.play,R.modelPlay,R.scenePlay=0,0,0; R.playAt=GetTime(); R.motionAt=R.playAt; R.ticks=0; R.light={}; R.lightAt=nil
    if mode=="live" then readLive(R.playAt)
    else
        local seed=db.seedRandom and newSeed() or db.seed
        R.sim=mode=="loop" and A.primeLoop(seed) or A.newState(seed)
        local m,k,n,g,day,thermal,_,ambient=sceneAt(0)
        if mode~="loop" then A.advance(R.sim,m,k,n,g,0,day,thermal,ambient) end
    end
    refresh()
end

local function initialize()
    if type(SkycoatDB)~="table" then SkycoatDB={} end
    if type(SkycoatSurface)~="table" then SkycoatSurface={} end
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
    R.clockAt=GetTime()
    R.clockBase=R.clockAt
    if not A.effectProfiles[db.effekt] then db.effekt=2 end
    if type(db.enabled)~="boolean" then db.enabled=true end
    if type(db.minimapIcon)~="boolean" then db.minimapIcon=true end
    for _,key in ipairs({"reduced","blitz","seedRandom","wischen"}) do if type(db[key])~="boolean" then db[key]=false end end
    if not A.finite(db.seed) or db.seed<1 or db.seed>2147483646 then db.seed=1729 end
    if type(db.calibration)~="table" then db.calibration={} end
    db.snowfallBackend=nil -- Retire the renderer preference from earlier saved settings.
    R.real=A.restoreState(SkycoatSurface.world,newSeed())
    R.realMotionAt=R.clockAt
    R.targetOwner=SkycoatSurface.targetOwner
    if R.real.kind then restorePending(SkycoatSurface.pending) end
    if UnitGUID then
        local owner=targetOwner()
        if not owner or owner~=R.targetOwner then A.retireTargetRunoff(R.real) end
        R.targetOwner=owner
    end
    if R.effectRate==0 then A.freezeFlightAir(R.real) end
    if first then R.restoredAt=R.clockAt end
    for _,key in ipairs(A.moduleKeys) do
        if type(db[key])~="boolean" then db[key]=true end
    end
    for _,key in ipairs(A.edgeKeys) do R.edges[key]=A.newOverhang(key) end
    R.surfaces.minimap=A.newSurface("minimap")
    R.surfaces.tracker=A.newSurface("tracker")
    nextLoaded=nextLoaded or type(QuestTargets_ToggleTargetTracker)=="function"
        or QuestTargetsFrame~=nil or QuestTargetsMaster~=nil
        or C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("QuestTargets")
    R.combat=InCombatLockdown and InCombatLockdown()
    readTargetPresence()
    invalidateProfiles()
    ready=true
    activate("live")
    A.registerOptions(db)
end
local function registerOptional(event)
    if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(event) then return false end
    local ok,result=pcall(driver.RegisterEvent,driver,event)
    return ok and result~=false
end
for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","PLAYER_LOGOUT","ZONE_CHANGED",
    "ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do driver:RegisterEvent(event) end
local layoutEvents={PLAYER_TARGET_CHANGED=true,UNIT_CLASSIFICATION_CHANGED=true,UNIT_PORTRAIT_UPDATE=true,
    UNIT_AURA=true,UPDATE_SHAPESHIFT_FORM=true,UPDATE_BONUS_ACTIONBAR=true,
    UPDATE_OVERRIDE_ACTIONBAR=true,UPDATE_VEHICLE_ACTIONBAR=true,PLAYER_SPECIALIZATION_CHANGED=true,
    PET_BATTLE_OPENING_START=true,PET_BATTLE_CLOSE=true,GAME_PAD_ACTIVE_CHANGED=true}
local unitKeys={player=true,target=true}
local chatKeys={}
for _,key in ipairs(A.chatWindowKeys) do chatKeys[key]=true end
local actionAddonKeys={xp=true}
for key in pairs(barKeys) do actionAddonKeys[key]=true end
local addonLayouts={Blizzard_Minimap=single.minimap,Blizzard_ObjectiveTracker=single.tracker,
    DaylightUI_InfoPanel=single.minimap,DaylightUI_UnitFrames=single.player,
    Blizzard_StatusTrackingBar=single.xp,Blizzard_UnitFrame=unitKeys,Blizzard_ActionBar=actionAddonKeys,
    Blizzard_ChatFrameBase=chatKeys,DaylightUI_ActionBars=barKeys,QuestTargets={next=true,nextbar=true}}
if EventRegistry and EventRegistry.RegisterCallback then
    local function keybindModeChanged() requestLayout(barKeys) end
    EventRegistry:RegisterCallback("QuickKeybindFrame.QuickKeybindModeEnabled",keybindModeChanged,A)
    EventRegistry:RegisterCallback("QuickKeybindFrame.QuickKeybindModeDisabled",keybindModeChanged,A)
end
for event in pairs(layoutEvents) do registerOptional(event) end
weatherEvent=registerOptional("WEATHER_CHANGED")
for _,event in ipairs({"DIEL_CYCLE_CHANGED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","CVAR_UPDATE","QUEST_LOG_UPDATE",
    "EDIT_MODE_LAYOUTS_UPDATED","UPDATE_CHAT_WINDOWS","UPDATE_FLOATING_CHAT_WINDOWS"}) do registerOptional(event) end
driver:SetScript("OnEvent",function(_,event,arg)
    if event=="ADDON_LOADED" then
        if arg=="QuestTargets" then
            nextLoaded=true
            if ready then refreshProfileMode(GetTime()) end
        end
        local adapterKeys=A.uiAddonLoaded and A.uiAddonLoaded(arg)
        if ready and adapterKeys then A.onUIAdapterChanged(adapterKeys) end
        if not ready and arg==addonName then initialize()
        elseif ready and arg=="Blizzard_Settings_Shared" then
            A.registerOptions(db)
            openRequestedOptions()
        elseif ready and not R.leavingWorld and addonLayouts[arg] then
            if arg=="Blizzard_Minimap" then A.updateMinimapButton(db,requestOptions) end
            A.onUIAdapterChanged(addonLayouts[arg])
        end
        return
    end
    if not ready then return end
    local now=GetTime()
    if event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" or event=="EDIT_MODE_LAYOUTS_UPDATED"
        or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_ENABLED" then A.invalidateUnitLayout() end
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_LOGIN" then
        readTargetPresence()
    end
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_ENTERING_WORLD" then
        local owner=targetOwner()
        if event=="PLAYER_TARGET_CHANGED" or not owner or R.targetOwner~=owner then
            A.retireTargetRunoff(R.real)
            A.retireTargetRunoff(R.sim)
        end
        R.targetOwner=owner
    end
    if event=="PLAYER_LOGOUT" then
        advanceReal(now)
        flushLiveRemainder(now)
        SkycoatSurface.world=A.saveState(R.real)
        SkycoatSurface.pending=savePending()
        SkycoatSurface.targetOwner=R.targetOwner
    elseif event=="PLAYER_LEAVING_WORLD" then
        suspendPreview(now)
        R.leavingWorld=true
        resetLayout(now)
        if sleepTimer then sleepTimer:Cancel(); sleepTimer=nil end
        driver:SetScript("OnUpdate",nil)
        clearBrush()
        clearProfiles()
        for _,edge in pairs(R.edges) do edge:hide() end
        for _,surface in pairs(R.surfaces) do surface:hide() end
    elseif R.leavingWorld and event~="PLAYER_ENTERING_WORLD" then
        return
    elseif event=="PLAYER_REGEN_DISABLED" then
        R.combat=true
        refresh()
    elseif event=="PLAYER_REGEN_ENABLED" then
        R.combat=false
        refreshProfileMode(now)
        invalidateProfiles()
        A.updateMinimapButton(db,requestOptions)
        openRequestedOptions()
        if R.targetIdle and targetAbsent then
            A.deferLayoutRefresh()
        elseif not hidden() and not (InCombatLockdown and InCombatLockdown()) then
            if not R.profileOnly and not R.layoutPending then startGlobalLayout(now,false) end
            wakeDriver()
        end
    elseif event=="CVAR_UPDATE" then
        if type(arg)=="string" and arg:lower()=="rotateminimap" then requestLayout(single.minimap) end
    elseif layoutEvents[event] then
        if event=="PLAYER_TARGET_CHANGED" then
            local locked=R.combat or (InCombatLockdown and InCombatLockdown())
            if not locked or targetAbsent then hideKey("target") end
            R.pointer=nil
            if locked then
                refresh(false)
            elseif targetAbsent and hidden() then
                if db.enabled and db.target and not R.targetIdle then refresh() end
            elseif R.targetIdle then
                -- Other frames and adapter obstacles may have changed while asleep.
                A.deferLayoutRefresh()
            elseif not hidden() then
                requestLayout(single.target)
            end
        elseif R.targetIdle and targetAbsent then
            return
        elseif event=="UNIT_AURA" or event=="UNIT_CLASSIFICATION_CHANGED" or event=="UNIT_PORTRAIT_UPDATE" then
            if not (issecretvalue and issecretvalue(arg)) and unitKeys[arg] and not (arg=="player" and A.weatherTargets.player)
                and (arg~="target" or not targetAbsent) then
                requestLayout(single[arg],true)
            end
        else
            requestLayout(barKeys,true)
            if event=="UPDATE_SHAPESHIFT_FORM" or event=="PLAYER_SPECIALIZATION_CHANGED" then
                requestLayout(single.player,true)
            end
        end
    elseif event=="UPDATE_CHAT_WINDOWS" or event=="UPDATE_FLOATING_CHAT_WINDOWS" then
        requestLayout(chatKeys)
    elseif event=="QUEST_LOG_UPDATE" then
        requestLayout(single.tracker,true)
    elseif event=="EDIT_MODE_LAYOUTS_UPDATED" or event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then
        -- Blizzard may still be setting up protected party frames on this stack.
        -- Run our placement and geometry work on the addon's next frame instead.
        if event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then R.scalePending=true end
        A.deferLayoutRefresh()
    else
        if event=="PLAYER_ENTERING_WORLD" then
            invalidateProfiles()
            R.leavingWorld=nil
            if not hidden() then wakeDriver() end
        end
        if event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD" then
            A.updateMinimapButton(db,requestOptions)
            if event=="PLAYER_LOGIN" and not db.effectSetupComplete then optionsRequested=true end
            openRequestedOptions()
        end
        if event=="PLAYER_ENTERING_WORLD" or event:find("^ZONE_CHANGED") then
            R.pointer=nil
            A.invalidateZoneClimate()
        end
        if event=="WEATHER_CHANGED" then R.events=R.events+1 end
        if sleepTimer and not hidden() then wakeDriver() end
        readLive(now); paint(now,true,nil,event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD")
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
    local sand=(profile.sand or 0)>=.5 and " · sandy ground" or ""
    return (" · Humidity %d%%"):format(math.floor(profile.humidity*100+.5))..sand
end
local function describeClimate()
    local l=R.live
    if l.thermal==nil then
        say("Player zone · "..(l.place or "Unknown location").." · Climate profile unavailable")
    else
        say("Player zone · "..airText(l.thermal,l.place)..(l.indoors and " · Indoor climate (model)" or " · Zone climate (model)")..
            (l.climateSource=="parent" and " · inherited from parent zone" or "")..ambientText(l.ambient)
            ..metalText(R.mode=="live" and R.real.surfaceC))
    end
end
local function manual(m,k,n,thermal,copyWeather,place,base,humidity)
    local t=R.manual
    local now=GetTime()
    paint(now,false)
    if R.mode=="live" then
        advanceReal(now)
        if copyWeather then
            -- A temperature probe starts with the actual wet footprint and
            -- independent material buffers. Live weather continues in R.real.
            R.sim=A.restoreState(A.saveState(R.real),R.real.seed)
        else R.sim=A.newState(db.seedRandom and newSeed() or db.seed) end
    end
    R.sim.film=nil
    if R.mode~="test" then
        clearBrush()
        R.ticks,R.play,R.modelPlay,R.scenePlay=0,0,0,0
        R.playAt,R.motionAt,R.light,R.lightAt=now,now,{},nil
    end
    R.mode="test"
    t.minute,t.kind,t.level,t.thermal,t.place=m,k,n,thermal,place
    t.zoneAmbient,t.humidityOverride=base,humidity
    t.ambient=humidity and {humidity=humidity,sand=base and base.sand or 0} or base
    if R.simulationRate>0 or not R.sim.kind then A.advance(R.sim,m,k,n,1,0,nil,thermal,t.ambient) end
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
    return sceneAt(R.mode=="demo" and R.scenePlay or R.modelPlay)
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
local function measurements()
    local l=R.live
    local ref=db.calibration[l.clientKind] or {}
    say("Client · "..label(l.clientKind,l.clientLevel).." · Type "..tostring(l.id or "–").." · Raw intensity "..tostring(l.raw or "–"))
    if hasLevel(l.clientKind) then
        say(("Measured references for %s · Light %s · Moderate %s · Heavy %s"):format(A.weatherNames[l.clientKind],
            tostring(ref[1] or "–"),tostring(ref[2] or "–"),tostring(ref[3] or "–")))
        if not (ref[1] and ref[2] and ref[3]) then say("Light is used until all three references are measured.") end
    end
end
local function status()
    readLive(GetTime())
    local m,k,n,_,_,thermal,place,ambient=sceneAt(R.mode=="demo" and R.scenePlay or R.modelPlay)
    say(modes[R.mode].." · "..timeText(m).." · "..label(k,n).." · Effect "..A.effectProfileNames[db.effekt]
        ..(R.mode~="live" and (" · Seed "..R.sim.seed.." · Air "..airText(thermal,place)..ambientText(ambient)..metalText(R.sim.surfaceC)) or ""))
    if R.mode=="demo" then
        local chapter=A.demoChapter(R.scenePlay,R.sim.seed)
        say(("Weather journey · %s · %d / %d s"):format(chapter,R.scenePlay%A.period.demo,A.period.demo))
    end
    say("Client · "..signal().." · WEATHER_CHANGED "..(weatherEvent and (R.events.." received") or "unavailable"))
    describeClimate()
    local parts={}
    for _,k in ipairs(A.moduleKeys) do
        local edge=R.edges[k]
        local active=profiles:isBound(k) or edge and edge.active or (R.surfaces[k] and R.surfaces[k].active)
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
            active=#members>0
        elseif k=="chat" then
            members={}
            for i,key in ipairs(A.chatWindowKeys) do
                if profiles:isBound(key) then members[#members+1]=tostring(i) end
            end
            active=#members>0
        end
        local state=not db[k] and "off" or (active and "active" or "idle")
        if k=="xp" and db.xp and A.xpWeatherSpan()=="COVERED" then state="covered (bars 3 + 4)" end
        local source=profiles:boundLayout(k) or edge and edge.active and edge.geom.provider
        if source then state=state.." ("..source..")" end
        if members and active then state=state.." ["..table.concat(members,", ").."]" end
        parts[#parts+1]=A.moduleNames[k].." "..state
    end
    say(table.concat(parts," · "))
    say("Skycoat "..(db.enabled and "on" or "off").." · Motion "..(db.reduced and "reduced" or "normal")
        .." · Brush "..(db.wischen and "on" or "off").." · Simulation "..db.simulationSpeed.."%")
    measurements()
end
local function help()
    say("/skycoat options · Open settings. /skycoat effect <subtle|balanced|immersive> · Select a profile.")
    say("/skycoat live · demo · extended · edges · loop · thaw · forge · climate-tour · sandstorm · material")
    say("/skycoat test <HH:MM|morning|day|dusk|night> <weather> [light|moderate|heavy]")
    say("/skycoat time <time> · weather <weather> · intensity <level>")
    say("Weather · clear, rain, snow, sandstorm, other, unknown, storm, fog, frost, dew, wind")
    say("/skycoat temperature <cold|mild|auto> · humidity <0–100|auto>")
    say("/skycoat climate [zone name] · Show live climate or try a zone. /skycoat status · Show current state.")
    say("/skycoat on · off · icon <on|off> · brush <on|off> · motion <reduced|normal> · lightning <on|off>")
    say("/skycoat simulation <0-200> · Material development. /skycoat speed <0-300> · Effect motion.")
    say("/skycoat module <minimap|tracker|player|target|actionbar|xp|chat|next|nextbar> <on|off>")
    if benchmark then say("/skybench · Open benchmark controls and results.") end
    say("/skycoat seed <number|fixed|random> · measure [light|moderate|heavy] · Capture a live weather reference.")
end

local commandAliases={
    options="optionen", effect="effekt", time="zeit", weather="wetter", intensity="staerke",
    temperature="temperatur", humidity="feuchte", climate="klima", icon="symbol",
    brush="wischen", module="modul", motion="bewegung", lightning="blitz", measure="messen",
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
    if not ready then return end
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
        if percent==(cmd=="simulation" and db.simulationSpeed or db.effectSpeed) then return end
        local now=GetTime()
        advanceReal(now)
        if cmd=="simulation" then flushLiveRemainder(now) end
        if R.mode~="live" and not R.paused then simulation(now) end
        R.playAt,R.motionAt=now,now
        if cmd=="simulation" then
            R.simulationRate,db.simulationSpeed=percent/100,percent
            SkycoatDB.simulationSpeed=percent
        else
            R.clockBase,R.clockAt=liveClock(now),now
            R.effectRate,db.effectSpeed=percent/100,percent
            if percent==0 then A.freezeFlightAir(R.real); A.freezeFlightAir(R.sim) end
            SkycoatDB.effectSpeed=percent
        end
        refresh(false)
        return
    end
    if modes[cmd] and cmd~="test" and #words==1 then
        activate(cmd); say(modes[cmd]..(cmd=="live" and " · current game data." or (" · Simulation · Seed "..R.sim.seed)))
    elseif cmd=="klima" then
        if arg then probeZone(input:match("^%s*%S+%s+(.+)$"))
        else readLive(GetTime()); describeClimate() end
    elseif cmd=="test" and (#words==3 or #words==4) then
        local m,k,n=timeArgument(arg),kinds[third],levels[argumentAliases[words[4]] or words[4] or "leicht"]
        if not m or not k or not n or (not hasLevel(k) and words[4]) then help(); return end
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
        manual(m,k,n,thermal,cmd=="temperatur" or cmd=="feuchte",cmd~="temperatur" and place or nil,base,humidity)
    elseif (cmd=="effekt" or cmd=="optionen") and #words==1 then
        requestOptions()
        if R.combat or (InCombatLockdown and InCombatLockdown()) then say("Settings will open after combat.") end
    elseif cmd=="symbol" and #words==2 and (arg=="an" or arg=="aus") then
        db.minimapIcon=arg=="an"
        A.updateMinimapButton(db,requestOptions)
        refresh()
    elseif cmd=="effekt" and #words==2 and (effectLevels[arg] or levels[arg]) then
        chooseEffect(effectLevels[arg] or levels[arg])
    elseif (cmd=="aus" or cmd=="an") and #words==1 then
        db.enabled=cmd=="an"; refresh(); say("Skycoat "..(db.enabled and "on" or "off")..".")
    elseif cmd=="modul" and #words==3 and A.moduleNames[arg] and (third=="an" or third=="aus") then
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
    elseif cmd=="wischen" and (#words==1 or (#words==2 and (arg=="an" or arg=="aus"))) then
        if arg then
            db.wischen=arg=="an"; clearBrush(); refresh()
        end
        say("Brush "..(db.wischen and "on. Move the cursor across deposits without pressing a mouse button." or "off."))
        if db.wischen and type(GetCursorPosition)~="function" then say("Cursor position is currently unavailable.") end
    elseif cmd=="bewegung" and #words==2 and (arg=="weniger" or arg=="normal") then
        db.reduced=arg=="weniger"; clearBrush(); refresh(); say("Motion "..(db.reduced and "reduced" or "normal")..".")
    elseif cmd=="blitz" and #words==2 and (arg=="an" or arg=="aus") then
        db.blitz=arg=="an"; refresh(); say("Lightning reflections "..(db.blitz and "on" or "off")..".")
    elseif cmd=="seed" and #words==2 then
        local n=tonumber(arg)
        if arg=="zufall" then db.seedRandom=true
        elseif arg=="fest" then db.seedRandom=false
        elseif n and A.finite(n) and n==math.floor(n) and n>=1 and n<=2147483646 then db.seed=n; db.seedRandom=false
        else say("Seed must be an integer from 1 to 2147483646, fixed, or random."); return end
        if R.mode~="live" then activate(R.mode) end
        say(db.seedRandom and "A new seed is chosen each time a demo starts." or ("Fixed seed "..db.seed.."."))
    elseif cmd=="messen" and (not arg or (levels[arg] and #words==2)) then
        readLive(GetTime())
        if arg then
            if R.mode~="live" then say("Switch to /skycoat live before capturing a weather reference."); return end
            if not A.measure(db.calibration,R.live.clientKind,levels[arg],R.live.raw) then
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

-- The optional companion is loaded after Skycoat. A release ships only the core folder.
function Skycoat_RegisterBenchmark(controller)
    benchmark=controller
    return A,wrapDriver,benchmarkContext,say,function(overrides,scene)
        local previousDB,previousMode,previousManual=db,R.mode,R.manual
        local previousSim,previousPlay,previousModelPlay,previousTicks,previousScene=R.sim,R.play,R.modelPlay,R.ticks,R.scenePlay
        db=setmetatable(overrides,{__index=previousDB})
        R.manual=scene
        activate("test")
        local function restoreScene()
            db,R.manual,R.mode=previousDB,previousManual,previousMode
            R.sim,R.play,R.modelPlay,R.ticks,R.scenePlay=previousSim,previousPlay,previousModelPlay,previousTicks,previousScene
            R.light,R.lightAt,R.playAt={},nil,GetTime()
            R.motionAt=R.playAt
            clearBrush()
            refresh(true)
        end
        local function finishWarmup()
            -- End the controlled warm-up at its actual frame boundary.
            if R.mode=="test" and R.manual==scene then simulation(GetTime()) end
            scene.simulationRate=nil
        end
        return restoreScene,finishWarmup
    end
end
