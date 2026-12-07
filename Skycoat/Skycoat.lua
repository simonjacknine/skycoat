local addonName, A = ...
local driver=CreateFrame("Frame")
local R={mode="live", live={}, manual={minute=1170,kind="rain",level=2}, light={}, surfaces={}, edges={},
    events=0, nextDraw=0, nextBind=0, nextRead=0, play=0, ticks=0, nonce=0}
A.runtime=R
local db,ready,weatherEvent,nextLoaded
local function say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffdfb780Skycoat|r  "..msg) end
local function newSeed()
    R.nonce=R.nonce+1
    local stamp=type(GetServerTime)=="function" and GetServerTime() or 8159
    return A.hash(stamp,math.floor(GetTime()*100)+R.nonce)
end

-- Keep the original subdivision of each observed interval. Only its execution
-- moves across frames. The live clock is sampled by both events and OnUpdate.
local pending,first,last={},1,0
function A.liveWorkPending() return first<=last end
local budgetAt,remaining
local function resetBudget(now)
    if budgetAt~=now then budgetAt,remaining=now,2 end
end
local function integrate(input,dt)
    A.advance(R.real,input.minute,input.kind,input.level,1,dt,input.day,input.thermal or "unlocated",input.ambient)
end
local function drainPending(now)
    resetBudget(now)
    while first<=last and remaining>0 do
        local entry=pending[first]
        integrate(entry,entry.dt)
        entry.steps=entry.steps-1
        remaining=remaining-1
        if entry.steps==0 then
            pending[first]=nil
            first=first+1
        end
    end
    if first>last then first,last=1,0 end
end
local function queueLive(input,steps,dt)
    local ambient=input.ambient
    last=last+1
    pending[last]={steps=steps,dt=dt,kind=input.kind,level=input.level,minute=input.minute,
        day=input.day,thermal=input.thermal,ambient=ambient and {humidity=ambient.humidity,sand=ambient.sand}}
end
local function advanceReal(now)
    local elapsed=now-(R.realAt or now)
    R.realAt=now
    drainPending(now)
    if not R.live.kind or elapsed<=0 then return end
    local steps=math.min(80,math.ceil(elapsed/.4))
    local dt=elapsed/steps
    local count=math.min(remaining,steps)
    for i=1,count do integrate(R.live,dt) end
    remaining=remaining-count
    if count<steps then queueLive(R.live,steps-count,dt) end
end

local function readLive(now)
    advanceReal(now)
    local l=R.live
    l.minute,l.day=A.readTime()
    l.kind,l.level,l.id,l.raw=A.readWeather(db.calibration)
    l.thermal,l.place,l.climateSource,l.ambient=A.readZoneClimate()
    -- Even an episode with no elapsed time changes the seeded site sequence.
    if first>last then integrate(l,0)
    elseif pending[last].kind~=l.kind then queueLive(l,1,0) end
    R.nextRead=now+4
end

local function savePending()
    if first>last then return end
    local entries={}
    for i=first,last do
        local entry=pending[i]
        entries[#entries+1]={steps=entry.steps,dt=entry.dt,kind=entry.kind,level=entry.level,
            minute=entry.minute,day=entry.day,thermal=entry.thermal,ambient=entry.ambient}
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
            or (entry.thermal~=nil and not A.finite(entry.thermal))
            or (entry.ambient~=nil and type(entry.ambient)~="table") then return end
    end
    for _,entry in ipairs(data.entries) do queueLive(entry,entry.steps,entry.dt) end
end

local function sceneAt(t)
    if R.mode=="demo" then return A.demoScene(t) end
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
    R.play=R.play+elapsed
    if R.mode=="loop" then A.sampleLoop(R.sim,R.play,elapsed); return R.sim end
    -- A real pause in display playback freezes the demonstration. Ordinary slow
    -- frames get the same 20 Hz simulation ticks as a high-refresh capture.
    local finish=math.floor(R.play*20+.000001)
    local dt=(simulationSpeeds[R.mode] or 1)/20
    for i=R.ticks+1,finish do
        local minute,kind,level,gain,day,thermal,_,ambient=sceneAt((i-.5)/20)
        A.advance(R.sim,minute,kind,level,gain,dt,day,thermal,ambient)
    end
    R.ticks=finish
    return R.sim
end

local function hidden()
    if not db.enabled then return true end
    for _,key in ipairs(A.moduleKeys) do
        if db[key] and (not A.optionalModules[key] or nextLoaded) then return false end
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

local function layerVisible(layer,locked)
    if locked and layer.retryInCombat then layer.active=true end
    layer.retryInCombat=nil
    if not layer.active then return false end
    if db[A.moduleSettingKey(layer.key)] and layer:sourceVisible() then return true end
    layer:hide()
    layer.retryInCombat=locked or nil
    return false
end


local function bindKey(key,ui)
    local changedLayout=false
    local surface,edge=R.surfaces[key],R.edges[key]
    local edgeWasActive=edge.active
    local host,art,arcs,clip
    if surface then
        if db[key] and not ui[key] then host,art,arcs,clip=A.findSurface(key,ui) end
        local changed=not surface.active or art~=surface.art or arcs~=surface.openArcs or (art and
            (surface.w~=art:GetWidth() or surface.h~=art:GetHeight() or art:GetAtlas()~=surface.atlas))
        local wasActive=surface.active
        local bound=surface:bind(host,art,arcs,clip)
        if wasActive~=surface.active or bound and (changed or not surface.drawnState) then changedLayout=true end
    end
    local geometry=db[A.moduleSettingKey(key)] and A.resolveEdges(key,host,art,clip and clip.open or arcs,ui) or nil
    if key=="target" and not geometry and R.targetStandby then
        local ok,visible=pcall(A.targetStandbyVisible)
        if db.target and ok and visible then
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

-- Cache target footprints in UIParent units. An unreadable rectangle can
-- affect any neighbour, so fall back to resolving every enabled target.
local function blockerBounds(ui,key)
    local boxes={}
    local function add(frame)
        if not frame then return true end
        if frame.IsForbidden and frame:IsForbidden() then return false end
        local shown=frame:IsVisible()
        if issecretvalue and issecretvalue(shown) then return false end
        if not shown then return true end
        local box=A.edgeBox(frame,UIParent,2)
        if not box then return false end
        boxes[#boxes+1]=box
        return true
    end
    if key=="target" and not add(TargetFrame) then return end
    local entry=ui[key]
    if entry then
        for _,frame in ipairs(entry.obstacles) do
            if not add(frame) then return end
        end
    end
    return boxes
end

local function intersects(box,obstacles)
    if not obstacles or not box then return true end
    for _,other in ipairs(obstacles) do
        if box.left<=other.right and other.left<=box.right and
            box.bottom<=other.top and other.bottom<=box.top then return true end
    end
    return false
end

local function affectedBy(key,keys,previous,current)
    if keys[key] then return true end
    local edge=R.edges[key]
    if not edge.active then
        -- A native surface can lose its binding through overlapsBand/freeArcs.
        -- Outer-only frames retain a geometry even when all quads are blocked.
        if R.surfaces[key] then return true end
        for changed in pairs(keys) do
            if not previous[changed] or not current[changed] then return true end
        end
        return false
    end
    local ok,box=pcall(A.edgeBox,edge.geom.anchor,UIParent,(A.maxOverhang+3)*edge.geom.scale)
    if not ok or not box then return true end
    for changed in pairs(keys) do
        if intersects(box,previous[changed]) or intersects(box,current[changed]) then return true end
    end
    return false
end

local function bindingSnapshot(keys)
    A.syncMinimapButtonSize()
    local ui=A.inspectUI(keys,R.uiSnapshot)
    R.uiSnapshot=ui
    local previous=R.blockerBounds or {}
    local current={}
    for _,key in ipairs(A.edgeKeys) do
        if not keys or keys[key] then
            local ok,boxes=pcall(blockerBounds,ui,key)
            current[key]=ok and boxes or nil
        else
            current[key]=previous[key]
        end
    end
    R.blockerBounds=current
    -- Standby geometry also depends on neighbouring blockers.
    R.targetStandby=not ui.target and A.resolveEdges("target",nil,nil,nil,ui,true) or nil
    return ui,previous,current
end

local function refreshBindings(now,keys)
    local ui,previous,current=bindingSnapshot(keys)
    local changed=false
    for _,key in ipairs(A.edgeKeys) do
        if not keys or affectedBy(key,keys,previous,current) then
            if bindKey(key,ui) then changed=true end
        end
    end
    if not keys then R.lastBind=now; R.nextBind=now+.55 end
    return changed
end

local function startScaleLayout()
    local keys,waiting={},{}
    for _,key in ipairs(A.edgeKeys) do
        local edge=R.edges[key]
        local list=edge.active and keys or waiting
        list[#list+1]=key
        edge:hide()
        if R.surfaces[key] then R.surfaces[key]:hide() end
    end
    for _,key in ipairs(waiting) do keys[#keys+1]=key end
    R.dirtyKeys=nil
    R.layoutBatch={keys=keys,index=1,ui=bindingSnapshot(),fresh=true}
end

local function advanceScaleLayout(now)
    local batch=R.layoutBatch
    -- The standby lookup in bindingSnapshot consumes the first build slot.
    local limit=batch.fresh and 1 or 2
    batch.fresh=nil
    for i=batch.index,math.min(#batch.keys,batch.index+limit-1) do
        bindKey(batch.keys[i],batch.ui)
        batch.index=i+1
    end
    if batch.index>#batch.keys then
        R.layoutBatch=nil
        R.lastBind=now
        R.nextBind=now+.55
    end
end

local function paint(now,force,touched,layoutNow)
    if layoutNow==nil then layoutNow=force end
    local locked=R.combat or (InCombatLockdown and InCombatLockdown())
    if hidden() then
        clearBrush()
        for _,layers in ipairs({R.surfaces,R.edges}) do
            for _,layer in pairs(layers) do
                layer.retryInCombat=locked and (layer.active or layer.retryInCombat) or nil
                layer:hide()
            end
        end
        R.playAt=now
        R.paused=true
        return
    end
    local editing=EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive()
    if editing then
        R.layoutPending=true
        return
    end
    if not locked and not force and now<R.nextBind and now>=(R.nextLayoutCheck or 0) then
        R.nextLayoutCheck=now+.20
        for _,edge in pairs(R.edges) do
            if edge:needsLayout() then R.nextBind=0; break end
        end
    end
    -- Existing addon-owned layers keep following their anchors during combat.
    -- Rebuild layouts only outside lockdown; unit and bar geometry may be secret.
    if locked and R.targetStandby and db.target then
        R.edges.target:useTargetStandby(R.targetStandby)
    elseif not locked and (layoutNow or R.dirtyKeys or now>=R.nextBind) and not R.layoutBatch then
        local targeted=not layoutNow and now<R.nextBind and R.dirtyKeys or nil
        R.dirtyKeys=nil
        if refreshBindings(now,targeted) then force=true end
    end
    local any=false
    for _,surface in pairs(R.surfaces) do
        if layerVisible(surface,locked) then any=true; force=force or not surface.drawnState end
    end
    for _,edge in pairs(R.edges) do
        if layerVisible(edge,locked) then any=true; force=force or not edge.drawnState end
    end
    if not any then clearBrush(); R.paused=true; R.playAt=now; R.nextDraw=now+.25; return end
    if R.paused then R.playAt=now; R.paused=false end
    local s=simulation(now)
    local minute,_,_,_,day=sceneAt(R.play)
    local l=R.light
    local oldPower,oldX,oldY,oldR,oldG=l.power,l.x,l.y,l.r,l.g
    A.mixLight(l,minute,day,R.mode=="live" and (now-(R.lightAt or now)) or nil)
    R.lightAt=now
    local glowStep=math.floor((s.glow or 0)*1024+.5)
    local steaming=(s.steam or 0)>.0005
    local heatChanged=glowStep~=R.drawnGlow or steaming~=R.drawnSteam
    local coating=math.floor((s.condensation or 0)*1024+.5)
    local drift=math.floor((s.drift or 0)*1024+.5)
    local clock=R.mode=="live" and now or R.play
    if touched then R.brushPending=true end
    local brushDraw=R.brushPending
    if brushDraw then
        R.brushPending=nil
        for _,edge in pairs(R.edges) do
            if edge.active and edge:brushAnimating(clock) then R.brushPending=true; break end
        end
    end
    local dynamic=R.mode~="live" or s.snow+s.wet+s.dust+s.frost+s.mist+s.wind+s.dew+s.rain+s.fall+s.blow+(s.ice or 0)+(s.runoffActive or 0)>.0005
        or steaming or heatChanged or coating~=R.drawnCoating or drift~=R.drawnDrift
        or (s.sandImpact or 0)>.0005 or brushDraw
    if dynamic or force or (R.edges.minimap.active and R.edges.minimap.compassDirty)
        or l.power~=oldPower or l.x~=oldX or l.y~=oldY or l.r~=oldR or l.g~=oldG then
        for _,surface in pairs(R.surfaces) do
            if surface.active then surface:draw(s,l,db,clock,R.mode=="loop",true) end
        end
        for _,edge in pairs(R.edges) do
            if edge.active then edge:draw(s,l,db,clock,R.mode=="loop",true) end
        end
        R.drawnGlow,R.drawnSteam=glowStep,steaming
        R.drawnCoating,R.drawnDrift=coating,drift
    elseif A.hasRegisteredEdgeEffects then
        for _,edge in pairs(R.edges) do
            if edge.active then A.publishEdgeEffects(edge,s,db,clock,R.mode=="loop",now) end
        end
    end
    local interval=.24
    if dynamic then
        interval=db.reduced and .16 or (R.mode=="live" and .10 or .049)
    end
    R.nextDraw=now+interval
end

local refresh,requestOptions,openRequestedOptions,update
local sleepTimer
local function wakeDriver()
    if R.leavingWorld then return end
    if sleepTimer then sleepTimer:Cancel(); sleepTimer=nil end
    driver:SetScript("OnUpdate",update)
end
local function wakeFromTimer(timer)
    if sleepTimer~=timer then return end
    sleepTimer=nil
    driver:SetScript("OnUpdate",update)
end
local function runEffectsDue(now)
    local due=A.nextEdgeEffectDue and A.nextEdgeEffectDue()
    if due and due<=now then A.runDueEdgeEffects(now) end
end
local function sleepUntilDraw(now)
    if R.mode~="live" or R.layoutPending or R.layoutBatch or R.dirtyKeys or A.liveWorkPending()
        or (A.hasTrackerFlights and A.hasTrackerFlights())
        or not (C_Timer and C_Timer.NewTimer) or R.nextDraw-now<.12 then return end
    local map=R.edges.minimap
    local surface=R.surfaces.minimap
    if map.active and map.geom.rotating or surface.active and surface.rotating then return end
    local s=R.real
    if db.wischen and not R.paused and s.snow+s.wet+s.dust+s.fall+s.rain+s.blow+
        s.condensation+s.drift+(s.runoffActive or 0)>.0005 then return end
    local due=A.nextEdgeEffectDue and A.nextEdgeEffectDue()
    local delay=math.min(R.nextDraw,R.nextRead,due or math.huge)-now
    if delay<.12 then return end
    if sleepTimer then sleepTimer:Cancel() end
    local timer
    timer=C_Timer.NewTimer(delay,function()
        if A.measureBenchmarkRoot then return A.measureBenchmarkRoot("Driver timer",wakeFromTimer,timer) end
        wakeFromTimer(timer)
    end)
    sleepTimer=timer
    driver:SetScript("OnUpdate",nil)
end
local function onUpdate()
    local now=GetTime()
    if A.guardTrackerFlights then A.guardTrackerFlights() end
    if first<=last then drainPending(now) end
    if EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive() then
        R.layoutPending=true
        R.pointer=nil
        return
    end
    if R.layoutPending then
        R.layoutPending=nil
        if not (InCombatLockdown and InCombatLockdown()) then A.updateMinimapButton(db,requestOptions) end
        if R.scalePending and not hidden() and not R.combat and not (InCombatLockdown and InCombatLockdown()) then
            R.scalePending=nil
            startScaleLayout()
        else
            R.scalePending=nil
            refresh()
        end
        openRequestedOptions()
        if not R.layoutBatch then return end
    end
    if R.layoutBatch then
        if R.combat or (InCombatLockdown and InCombatLockdown()) then
            R.layoutBatch=nil
            R.nextBind=0
        else
            advanceScaleLayout(now)
        end
        R.nextDraw=0
    end
    R.edges.minimap:guardCompass()
    local touched=not R.dirtyKeys and db.wischen and A.pollBrush(R,db,now)
    if not touched and not R.dirtyKeys and now+.000001<R.nextDraw then
        -- A native rotating compass can move between ordinary material ticks.
        R.surfaces.minimap:guardCompass()
        runEffectsDue(now)
        return
    end
    if now>=R.nextRead then readLive(now) end
    paint(now,false,touched)
    runEffectsDue(now)
    if not hidden() then sleepUntilDraw(now) end
end
update=onUpdate
local benchmark=A.newBenchmark(addonName,say)
local function sampleVisibleRegions()
    local visible=0
    for _,surface in pairs(R.surfaces) do
        if surface.active and surface.frame:IsVisible() then
            for _,layer in pairs(surface.layers) do
                for i=1,layer.allocated do
                    if layer[i].alpha>0 then visible=visible+1 end
                end
            end
        end
    end
    for _,edge in pairs(R.edges) do
        if edge.active and edge.frame:IsVisible() then
            local contactVisible=edge.contactFrame and edge.contactFrame:IsVisible()
            for _,group in pairs(edge.pool) do
                for _,sprite in pairs(group) do
                    if sprite.shown and (sprite.owner~=edge.contactFrame or contactVisible) then visible=visible+1 end
                end
            end
        end
    end
    A.sampleBenchmarkPeak("Visible effect regions",visible)
end
local function installBenchmark(profiler,detail)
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
        A.seedAdapterBenchmarkCounters(A.countBenchmark)
        paint=profiler:wrap("Paint (all entry points)",paint)
        profiler:watch("Brush input",A,"pollBrush")
        profiler:watch("Minimap edge guard",R.edges.minimap,"guardCompass")
        profiler:watch("Minimap surface guard",R.surfaces.minimap,"guardCompass")
        profiler:watch("Inspect UI",A,"inspectUI")
        profiler:watch("Resolve edges",A,"resolveEdges")
        profiler:watch("Material simulation",A,"advance")
        profiler:watch("Runoff simulation",A,"advanceRunoff")
        if A.drawTrackerSnowfall then profiler:watch("Tracker snowfall",A,"drawTrackerSnowfall") end
        for id,definition in pairs(A.effects or {}) do profiler:watch("Effect "..id,definition,"update") end
        for key,surface in pairs(R.surfaces) do profiler:watch("Surface "..key,surface,"draw") end
        for key,edge in pairs(R.edges) do profiler:watch("Edge "..key,edge,"draw") end
    end
    return function()
        paint=originalPaint
        update=onUpdate
        if driver:GetScript("OnUpdate")==measuredUpdate then driver:SetScript("OnUpdate",update) end
        if driver:GetScript("OnEvent")==measuredEvent then driver:SetScript("OnEvent",event) end
    end,detail and sampleVisibleRegions or nil
end

local function benchmarkContext()
    local state=R.mode=="live" and R.real or R.sim
    local _,kind,level=sceneAt(R.play)
    return ("%s/%s/%s · seed %s · effect %s · motion %s · brush %s · snowfall %s · Skycoat %s")
        :format(R.mode,kind or "unknown",level or "-",state.seed or "-",db.effekt,
            db.reduced and "reduced" or "normal",db.wischen and "on" or "off",
            db.snowfallBackend or "legacy",db.enabled and "on" or "off")
end

function A.deferLayoutRefresh()
    R.layoutPending=true
    wakeDriver()
end
refresh=function(layoutNow)
    if sleepTimer then sleepTimer:Cancel(); sleepTimer=nil end
    if R.layoutBatch then R.layoutBatch=nil; layoutNow=true end
    local now=GetTime()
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

A.onUIAdapterChanged=function(keys)
    if not ready or hidden() or R.leavingWorld then return end
    if R.combat or (InCombatLockdown and InCombatLockdown()) then R.nextBind=0; return end
    R.dirtyKeys=R.dirtyKeys or {}
    for key in pairs(keys) do R.dirtyKeys[key]=true end
    if R.layoutBatch then R.layoutPending=true; R.scalePending=true end
    wakeDriver()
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
    R.mode=mode; R.play=0; R.playAt=GetTime(); R.ticks=0; R.light={}; R.lightAt=nil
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
    if not A.effectGain[db.effekt] then db.effekt=2 end
    if type(db.enabled)~="boolean" then db.enabled=true end
    if type(db.minimapIcon)~="boolean" then db.minimapIcon=true end
    for _,key in ipairs({"reduced","blitz","seedRandom","wischen"}) do if type(db[key])~="boolean" then db[key]=false end end
    if not A.finite(db.seed) or db.seed<1 or db.seed>2147483646 then db.seed=1729 end
    if type(db.calibration)~="table" then db.calibration={} end
    if db.snowfallBackend~="lua" and db.snowfallBackend~="native" then db.snowfallBackend="legacy" end
    R.nativeTrackerRequested=db.snowfallBackend=="native"
    R.real=A.restoreState(SkycoatSurface.world,newSeed())
    if R.real.kind then restorePending(SkycoatSurface.pending) end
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
    UNIT_AURA=true,UPDATE_SHAPESHIFT_FORM=true,ACTIONBAR_PAGE_CHANGED=true,UPDATE_BONUS_ACTIONBAR=true,
    UPDATE_OVERRIDE_ACTIONBAR=true,UPDATE_VEHICLE_ACTIONBAR=true,PLAYER_SPECIALIZATION_CHANGED=true,
    SPELL_ACTIVATION_OVERLAY_GLOW_SHOW=true,SPELL_ACTIVATION_OVERLAY_GLOW_HIDE=true}
for event in pairs(layoutEvents) do registerOptional(event) end
weatherEvent=registerOptional("WEATHER_CHANGED")
for _,event in ipairs({"DIEL_CYCLE_CHANGED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","CVAR_UPDATE","QUEST_LOG_UPDATE",
    "EDIT_MODE_LAYOUTS_UPDATED"}) do registerOptional(event) end
driver:SetScript("OnEvent",function(_,event,arg)
    if event=="ADDON_LOADED" then
        if arg=="QuestTargets" then nextLoaded=true end
        local adapterKeys=A.uiAddonLoaded and A.uiAddonLoaded(arg)
        if ready and adapterKeys then A.onUIAdapterChanged(adapterKeys) end
        if not ready and arg==addonName then initialize()
        elseif ready and arg=="Blizzard_Settings_Shared" then
            A.registerOptions(db)
            openRequestedOptions()
        elseif ready and arg=="Blizzard_Minimap" then
            A.updateMinimapButton(db,requestOptions)
            refresh()
        elseif ready and (arg=="Blizzard_ObjectiveTracker" or arg=="Blizzard_UnitFrame" or arg=="Blizzard_ActionBar" or arg=="QuestTargets") then refresh() end
        return
    end
    if not ready then return end
    local now=GetTime()
    if event=="PLAYER_LOGOUT" then
        advanceReal(now)
        SkycoatSurface.world=A.saveState(R.real)
        SkycoatSurface.pending=savePending()
    elseif event=="PLAYER_LEAVING_WORLD" then
        R.leavingWorld=true
        R.layoutBatch,R.dirtyKeys=nil,nil
        if sleepTimer then sleepTimer:Cancel(); sleepTimer=nil end
        driver:SetScript("OnUpdate",nil)
        clearBrush()
        for _,edge in pairs(R.edges) do edge:hide() end
        for _,surface in pairs(R.surfaces) do surface:hide() end
    elseif R.leavingWorld and event~="PLAYER_ENTERING_WORLD" then
        return
    elseif event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then
        R.combat=event=="PLAYER_REGEN_DISABLED"; refresh()
        if not R.combat then
            A.updateMinimapButton(db,requestOptions)
            openRequestedOptions()
        end
    elseif event=="CVAR_UPDATE" then
        if type(arg)=="string" and arg:lower()=="rotateminimap" then refresh() end
    elseif layoutEvents[event] then
        if event=="PLAYER_TARGET_CHANGED" then
            if R.combat or (InCombatLockdown and InCombatLockdown()) then
                refresh()
            elseif not hidden() then
                R.edges.target:hide()
                R.pointer=nil
                R.dirtyKeys=R.dirtyKeys or {}
                R.dirtyKeys.target=true
                if R.layoutBatch then R.layoutPending=true; R.scalePending=true end
                wakeDriver()
            end
        elseif event~="UNIT_AURA" or arg=="target" or arg=="player" then
            R.nextBind=math.min(R.nextBind, math.max(now,(R.lastBind or 0)+.16))
        end
    elseif event=="QUEST_LOG_UPDATE" then
        R.nextBind=0
    elseif event=="EDIT_MODE_LAYOUTS_UPDATED" or event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then
        -- Blizzard may still be setting up protected party frames on this stack.
        -- Run our placement and geometry work on the addon's next frame instead.
        if event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then R.scalePending=true end
        A.deferLayoutRefresh()
    else
        if event=="PLAYER_ENTERING_WORLD" then
            R.leavingWorld=nil
            if not hidden() then wakeDriver() end
        end
        if event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD" then
            A.updateMinimapButton(db,requestOptions)
            if event=="PLAYER_LOGIN" and not db.effectSetupComplete then optionsRequested=true end
            openRequestedOptions()
        end
        if event=="PLAYER_ENTERING_WORLD" or event:find("^ZONE_CHANGED") then R.pointer=nil end
        if event=="WEATHER_CHANGED" then R.events=R.events+1 end
        if sleepTimer and not hidden() then wakeDriver() end
        readLive(now); paint(now,true,nil,event~="WEATHER_CHANGED" and event~="DIEL_CYCLE_CHANGED")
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
local function hasLevel(k) return k~="clear" and k~="unknown" end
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
        say("Player zone · "..airText(l.thermal,l.place).." · Zone climate (model)"..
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
    if R.mode~="test" then clearBrush(); R.ticks=0; R.play=0; R.playAt=now end
    R.mode="test"
    t.minute,t.kind,t.level,t.thermal,t.place=m,k,n,thermal,place
    t.zoneAmbient,t.humidityOverride=base,humidity
    t.ambient=humidity and {humidity=humidity,sand=base and base.sand or 0} or base
    A.advance(R.sim,m,k,n,1,0,nil,thermal,t.ambient)
    refresh()
    say("Manual test · "..timeText(m).." · "..label(k,n).." · Simulated air "..airText(thermal,place)..ambientText(t.ambient))
end
local function currentSelection()
    if R.mode=="live" then
        local l=R.live
        return l.minute or (l.day==false and 1380 or 780),l.kind,l.level,1,l.day,l.thermal,l.place,l.ambient
    elseif R.mode=="test" then
        local t=R.manual
        return t.minute,t.kind,t.level,1,t.day,t.thermal,t.place,t.zoneAmbient,t.humidityOverride
    end
    return sceneAt(R.play)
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
    local ref=db.calibration[l.kind] or {}
    say("Client · "..label(l.kind,l.level).." · Type "..tostring(l.id or "–").." · Raw intensity "..tostring(l.raw or "–"))
    if hasLevel(l.kind) then
        say(("Measured references for %s · Light %s · Moderate %s · Heavy %s"):format(A.weatherNames[l.kind],
            tostring(ref[1] or "–"),tostring(ref[2] or "–"),tostring(ref[3] or "–")))
        if not (ref[1] and ref[2] and ref[3]) then say("Light is used until all three references are measured.") end
    end
end
local function status()
    readLive(GetTime())
    local m,k,n,_,_,thermal,place,ambient=sceneAt(R.play)
    say(modes[R.mode].." · "..timeText(m).." · "..label(k,n).." · Effect "..A.effectProfileNames[db.effekt]
        ..(R.mode~="live" and (" · Seed "..R.sim.seed.." · Air "..airText(thermal,place)..ambientText(ambient)..metalText(R.sim.surfaceC)) or ""))
    say("Client · "..signal().." · WEATHER_CHANGED "..(weatherEvent and (R.events.." received") or "unavailable"))
    describeClimate()
    local parts={}
    for _,k in ipairs(A.moduleKeys) do
        local active=R.edges[k].active or (R.surfaces[k] and R.surfaces[k].active)
        local bars
        if k=="actionbar" then
            bars={}
            for i=1,8 do
                local edge=R.edges[i==1 and k or k..i]
                if edge.active then bars[#bars+1]=tostring(i) end
            end
            active=#bars>0
        end
        local state=not db[k] and "off" or (active and "active" or "idle")
        if R.edges[k].active and R.edges[k].geom.provider then state=state.." ("..R.edges[k].geom.provider..")" end
        if bars and active then state=state.." ["..table.concat(bars,", ").."]" end
        parts[#parts+1]=A.moduleNames[k].." "..state
    end
    say(table.concat(parts," · "))
    say("Skycoat "..(db.enabled and "on" or "off").." · Motion "..(db.reduced and "reduced" or "normal")
        .." · Brush "..(db.wischen and "on" or "off"))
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
    say("/skycoat module <minimap|tracker|player|target|actionbar|xp|next|nextbar> <on|off>")
    say("/skycoat snowfall [legacy|lua|native] · Select the outer quest tracker snow renderer.")
    say("/skycoat benchmark [seconds|detail [seconds]|stop|report] · Profile Skycoat in the current scene.")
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
        return benchmark:command(arg,third,benchmarkContext(),installBenchmark)
    elseif cmd=="modul" then
        local aliases={spieler="player",ziel="target",aktionsleiste="actionbar",nextleiste="nextbar"}
        arg=aliases[arg] or arg
    end
    if cmd=="snowfall" then
        if #words==2 and (arg=="legacy" or arg=="lua" or arg=="native") then
            local native=arg=="native"
            local rebind=native~=R.nativeTrackerRequested
            db.snowfallBackend=arg
            R.nativeTrackerRequested=native
            refresh(rebind)
        end
        say("Tracker snowfall: "..(db.snowfallBackend or "legacy").." (legacy, lua, native)")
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
            if not A.measure(db.calibration,R.live.kind,levels[arg],R.live.raw) then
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
