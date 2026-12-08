local _,A=...
local floor,min,max=math.floor,math.min,math.max
local accelerated={demo=true,schmelze=true,lang=true}
local function releaseSprite(r)
    if A.stopNativeSnowflake then A.stopNativeSnowflake(r) end
    if r.shown then r.t:Hide(); r.shown=false end
    r.effectPass,r.flight,r.flightSeed=nil,nil,nil
end
local function release(instance)
    for _,r in pairs(instance.edge.pool.flakes or {}) do releaseSprite(r) end
end
function A.releaseSnowfall(edge)
    A.releaseEffect(edge.snowfallInstance)
    edge.snowfallInstance=nil
end

-- The pilot owns one family on one edge, capped by the twelve existing
-- stations. Charge new flights before allocating any texture. Logical flight
-- numbers always come from flow, including after skipped or delayed frames.
local function allowStart(instance,i,flight,seed)
    if instance.flights[i]==flight and instance.seeds[i]==seed then return instance.admitted[i] end
    local allow=instance.starts<instance.frameLimit and instance.tokens>=1
    instance.flights[i],instance.seeds[i],instance.admitted[i]=flight,seed,allow
    if allow then
        instance.starts=instance.starts+1
        instance.tokens=instance.tokens-1
    end
    if A.countBenchmark then A.countBenchmark(allow and "Snowfall starts" or "Snowfall skipped starts",1) end
    return allow
end

local function drawPose(edge,face,i,u,asset,size,rise,phase,alpha,serial,seed)
    if face=="top" then
        return edge:effectSprite("flakes",i,1,asset,"top",u,size,size,(1-phase)*rise,
            alpha,.87,.94,1,nil,serial,seed)
    end
    local x,y,nx,ny,w,room=A.edgePoint(edge.geom,face,u,size)
    if not x then return end
    local side=ny==0
    local extent=min(w,side and A.maxOverhang or room)
    local lift=(1-phase)*min(rise,side and 12 or room-extent)
    return edge:effectQuad("flakes",i,1,asset,x+nx*(extent*.5+.08),y+ny*extent*.5+lift,
        0,1,extent,extent,alpha,.87,.94,1,nil,nil,nil,serial,seed)
end

-- The seed and contour count fix the launch stations. Wind, phase, load and
-- collision clearance are sampled again for each moving flake.
local function flightStations(edge,seed,count)
    local stations=edge.snowfallStations
    if not stations then stations={}; edge.snowfallStations=stations end
    if stations.seed==seed and stations.count==count then return stations end
    local half=math.ceil(count/2)
    for i=1,count do
        local index=i%2==1 and (i+1)/2 or half+i/2
        local u,v,q=edge:effectPlacement(seed,index,count)
        local station=stations[i]
        if not station then station={}; stations[i]=station end
        station.u,station.variant,station.variation=u,v,q
        station.asset,station.stagger="OverFlake"..v,(q+.382*i)%1
        station.speed,station.loopSpeed=.57+.41*q,1+i%2
        station.size,station.rise=3.3+3.3*q,12+3*q
    end
    stations.seed,stations.count=seed,count
    return stations
end

local function drawStation(edge,instance,s,face,i,station,seed,peak,reduced,loop)
    local u,v,q,stagger=station.u,station.variant,station.variation,station.stagger
    local speed=loop and station.loopSpeed or station.speed
    local flight=s.flow*speed+stagger
    local serial=floor(flight)
    if instance and not allowStart(instance,i,serial,seed) then return end
    local phase=reduced and stagger or flight%1
    local size,rise=station.size+s.fall,station.rise
    local rate=A.runtime.effectRate or 1
    local native=rate>0 and instance and instance.nativeAllowed and face=="top"
    local nativeSpeed=native and rate*speed*(loop and .2 or (.24+.78*s.wind))
    if native then
        local r=A.keepNativeSnowflake(edge,instance,i,serial,seed,phase,nativeSpeed,u,size,rise,peak,v,s.windX,loop,q)
        if r and r.shown then return r end
    end
    if instance then A.stopNativeSnowflake(edge.pool.flakes and edge.pool.flakes[i]) end
    local drift=reduced and 0 or (.018*s.windX+.007*math.sin(2*math.pi*phase+q))*(1-phase)
    local envelope=reduced and .70 or min(1,phase/.17,(1-phase)/.17)
    local r=drawPose(edge,face,i,u+drift,station.asset,size,rise,phase,peak*envelope,serial,seed)
    if r and native then
        A.nativeSnowflake(edge,instance,i,r,serial,seed,phase,nativeSpeed,u,size,rise,peak,v,s.windX,loop,q)
    end
    return r
end

function A.renderEdgeSnowfall(edge,s,fx,reduced,loop,instance)
    if instance and instance.nativeAllowed and not A.trackerFlightGeometryReady(edge) then return end
    local g=edge.geom
    local face=g.groups.snow and "snow" or "top"
    local count=edge.effectSlots(g,face,19,12)
    if count==0 then return end
    local seed=s.fallSeed or s.seed
    local stations=flightStations(edge,seed,count)
    for i=1,count do
        local amount=A.smooth(s.fall*(count+1)-(i-1)*.86)
        if amount>0 then
            local r=drawStation(edge,instance,s,face,i,stations[i],seed,fx*amount*.98,reduced,loop)
            if r and instance then r.effectPass=instance.pass end
        end
    end
end

local function update(instance,c)
    local edge=instance.edge
    instance.pass=instance.pass+1
    local elapsed=instance.lastTime and max(0,c.now-instance.lastTime) or 0
    instance.tokens=min(36,(instance.tokens or 36)+elapsed*36)
    if instance.lastTime~=c.now then instance.starts=0 end
    instance.lastTime=c.now
    A.renderEdgeSnowfall(edge,c.state,c.fx,c.reduced,c.loop,instance)
    local visible=0
    for _,r in pairs(edge.pool.flakes or {}) do
        if r.effectPass~=instance.pass and r.shown then releaseSprite(r) end
        if r.shown then visible=visible+1 end
    end
    if A.sampleBenchmarkPeak then A.sampleBenchmarkPeak("Visible tracker flakes",visible) end
    if A.countBenchmark then A.countBenchmark("Tracker snowfall updates",1) end
    if not c.reduced then return c.now end
end
A.registerEffect({id="snowfall",salt=3109,layer="edge",clock="flow",
    activation={"fall"},channels={"fall","fallSeed","wind","windX"},requires={"top"},
    isActive=function(s) return s.fall>0 end,update=update,release=release})

function A.drawTrackerSnowfall(edge,s,db,fx,loop,clock)
    local mode=db.snowfallBackend or "legacy"
    local g=edge.geom
    local pilot=(mode=="lua" or mode=="native") and not g.provider and not g.uiShape and ObjectiveTrackerFrame
        and g.owner==ObjectiveTrackerFrame.Header and g.groups.top and #g.groups.top>0
    local instance=edge.snowfallInstance
    if instance and (not pilot or instance.mode~=mode or instance.geometry~=g or instance.context.state~=s
        or not instance.definition.isActive(s)) then
        A.releaseSnowfall(edge)
        instance=nil
    end
    if not pilot then
        if s.fall>0 then
            A.renderEdgeSnowfall(edge,s,fx,db.reduced,loop)
            if A.countBenchmark then A.countBenchmark("Tracker snowfall updates",1) end
            if A.sampleBenchmarkPeak then
                local visible=0
                for _,r in pairs(edge.pool.flakes or {}) do
                    if r.shown and r.pass==edge.pass then visible=visible+1 end
                end
                A.sampleBenchmarkPeak("Visible tracker flakes",visible)
            end
        end
        return
    end
    if not instance then
        if not A.effects.snowfall.isActive(s) then return end
        instance=A.newEffectInstance("snowfall",edge)
        instance.mode,instance.flights,instance.seeds,instance.admitted=mode,{},{},{}
        instance.frameLimit=12
        edge.snowfallInstance=instance
    end
    local c=instance.context
    local native=mode=="native" and not db.wischen and not db.reduced
        and not accelerated[A.runtime.mode] and not A.runtime.paused
    local changed=c.state~=s or c.fx~=fx or c.loop~=loop or c.reduced~=db.reduced or c.fall~=s.fall
        or c.seed~=(s.fallSeed or s.seed) or c.windX~=s.windX or native~=instance.nativeAllowed or edge.swats~=nil
        or c.swatted
    c.now,c.clock,c.state,c.fx,c.reduced,c.loop=GetTime(),clock,s,fx,db.reduced,loop
    c.fall,c.seed,c.windX,c.swatted=s.fall,s.fallSeed or s.seed,s.windX,edge.swats~=nil
    instance.nativeAllowed=native
    A.updateEffect(instance,c,changed)
end
