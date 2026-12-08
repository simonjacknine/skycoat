local _,A=...
local floor,min,max=math.floor,math.min,math.max
local function releaseSprite(r)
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

-- Each edge owns one flake family capped at twelve stations. Charge new flights before allocating any texture. Logical flight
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
        station.u,station.variation=u,q
        station.asset,station.stagger="OverFlake"..v,(q+.382*i)%1
        station.speed,station.loopSpeed=.57+.41*q,1+i%2
        station.size,station.rise=3.3+3.3*q,12+3*q
    end
    stations.seed,stations.count=seed,count
    return stations
end

local function drawStation(edge,instance,s,face,i,station,seed,peak,reduced,loop)
    local speed=loop and station.loopSpeed or station.speed
    local flight=s.flow*speed+station.stagger
    local serial=floor(flight)
    if not allowStart(instance,i,serial,seed) then return end
    local phase=reduced and station.stagger or flight%1
    local q=station.variation
    local drift=reduced and 0 or (.018*s.windX+.007*math.sin(2*math.pi*phase+q))*(1-phase)
    local envelope=reduced and .70 or min(1,phase/.17,(1-phase)/.17)
    return drawPose(edge,face,i,station.u+drift,station.asset,station.size+s.fall,station.rise,
        phase,peak*envelope,serial,seed)
end

local function renderSnowfall(edge,s,fx,reduced,loop,instance)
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
            if r then r.effectPass=instance.pass end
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
    renderSnowfall(edge,c.state,c.fx,c.reduced,c.loop,instance)
    local visible=0
    local countVisible=edge.key=="tracker" and A.sampleBenchmarkPeak
    for _,r in pairs(edge.pool.flakes or {}) do
        if r.effectPass~=instance.pass and r.shown then releaseSprite(r) end
        if countVisible and r.shown then visible=visible+1 end
    end
    if countVisible then countVisible("Visible tracker flakes",visible) end
    if edge.key=="tracker" and A.countBenchmark then A.countBenchmark("Tracker snowfall updates",1) end
    if not c.reduced then return c.now end
end
A.registerEffect({id="snowfall",salt=3109,layer="edge",clock="flow",
    activation={"fall"},channels={"fall","fallSeed","wind","windX"},requires={"top"},
    isActive=function(s) return s.fall>0 end,update=update,release=release})

-- Snowfall paints with the edge so it uses the same visibility and clipping as
-- the other weather families, including the already-bound combat geometry.
function A.drawEdgeSnowfall(edge,s,db,fx,loop,clock)
    local instance=edge.snowfallInstance
    if s.fall<=0 then
        if instance then A.releaseSnowfall(edge) end
        return
    end
    if instance and (instance.geometry~=edge.geom or instance.context.state~=s) then
        A.releaseSnowfall(edge)
        instance=nil
    end
    if not instance then
        local group=edge.geom.groups.snow or edge.geom.groups.top
        if not group or not group[1] then return end
        instance=A.newEffectInstance("snowfall",edge)
        instance.flights,instance.seeds,instance.admitted={},{},{}
        instance.frameLimit=12
        edge.snowfallInstance=instance
    end
    local c=instance.context
    local seed=s.fallSeed or s.seed
    local changed=c.state~=s or c.fx~=fx or c.loop~=loop or c.reduced~=db.reduced or c.fall~=s.fall
        or c.seed~=seed or c.windX~=s.windX or c.bearing~=edge.bearing or edge.swats~=nil or c.swatted
    c.now,c.clock,c.state,c.fx,c.reduced,c.loop=GetTime(),clock,s,fx,db.reduced,loop
    c.fall,c.seed,c.windX,c.bearing,c.swatted=s.fall,seed,s.windX,edge.bearing,edge.swats~=nil
    A.updateEffect(instance,c,changed)
end
