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

-- Each edge owns one bounded flake family. Charge new flights before allocating any texture. Logical flight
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

-- One deterministic draw per logical flight, including after skipped frames.
-- Fold the high and low bits together so successive landings do not march
-- along the ledge by the constant increment of a linearly salted hash.
function A.sampleSnowFlight(row,seed,salt,serial)
    if row.pathSeed==seed and row.pathSerial==serial then return false end
    local k=A.hash(seed,salt+serial*617)
    local event=A.hash(k,(k%65536)*floor(k/65536)%65521)
    local launch=A.hash(event,137)
    local bend=A.hash(launch,391)
    row.pathSeed,row.pathSerial=seed,serial
    row.landing=event/2147483647
    row.launchSkew=2*(launch/2147483647)-1
    row.bendSkew=2*(bend/2147483647)-1
    row.liftScale=.72+.40*A.unit(bend,193)
    return true
end

-- A quadratic path ends on its sampled ledge. Constraining both control
-- points keeps every intermediate point on the same connected segment.
function A.snowFlightOffset(row,phase,wind)
    local scale,lo,hi=row.pathScale,row.pathMin,row.pathMax
    local launch=max(lo,min(hi,(row.launchSkew-wind)*scale))
    local bend=max(lo,min(hi,(row.bendSkew-.45*wind)*scale))
    local left=1-phase
    return left*(left*launch+2*phase*bend)
end

function A.prepareFlightStation(g,face,station)
    local group=g.groups[face]
    station.line=nil
    if not group or not group[1] then return end
    local start,at=0,station.u*group.length
    for _,seg in ipairs(group) do
        local finish=start+seg.len
        if at<=finish then
            station.pathMin=(start-at)/group.length+1e-10
            station.pathMax=(finish-at)/group.length-1e-10
            station.pathScale=min(.09,14/group.length)
            if not seg.r and seg.tx then
                station.line,station.start,station.finish=seg,start,finish
                station.length=group.length
            end
            return
        end
        start=finish
    end
end
function A.flightPoint(g,face,u,width,station,seam)
    local seg=station.line
    if seg and u>=0 and u<=.999999 then
        local at=u*station.length
        if at>station.start and at<=station.finish then
            width=min(width,seg.len*.95)
            local inset=seam and max(0,width*.5-seam) or width*.5
            local along=inset+(seg.len-2*inset)*((at-station.start)*seg.invLen)
            return seg.x1+seg.tx*along,seg.y1+seg.ty*along,seg.nx,seg.ny,width,seg.room
        end
    end
    return A.edgePoint(g,face,u,width,nil,seam)
end

local function drawPose(edge,face,i,u,asset,size,rise,phase,alpha,serial,seed,station)
    if face=="top" then
        return edge:effectSprite("flakes",i,1,asset,"top",u,size,size,(1-phase)*rise,
            alpha,.87,.94,1,nil,serial,seed,nil,station)
    end
    size,rise=size*edge.profile.scale,rise*edge.profile.scale
    local x,y,nx,ny,w,room=A.flightPoint(edge.geom,face,u,size,station)
    if not x then return end
    local side=ny==0
    local extent=min(w,side and edge.profile.reach or room)
    local lift=(1-phase)*min(rise,side and 12 or room-extent)
    return edge:effectQuad("flakes",i,1,asset,x+nx*(extent*.5+.08),y+ny*extent*.5+lift,
        0,1,extent,extent,alpha,.87,.94,1,nil,nil,nil,serial,seed)
end

-- Each emitter keeps a stable clock, even as its flights choose new ledges.
local function flightStations(edge,seed,count)
    local stations=edge.snowfallStations
    if not stations then stations={}; edge.snowfallStations=stations end
    if stations.seed==seed and stations.count==count and stations.geometry==edge.geometryVersion then return stations end
    local half=math.ceil(count/2)
    for i=1,count do
        local index=i%2==1 and (i+1)/2 or half+i/2
        local _,v,q=edge:effectPlacement(seed,index,count)
        local station=stations[i]
        if not station then station={}; stations[i]=station end
        station.pathSerial=nil
        station.asset,station.stagger="OverFlake"..v,(q+.382*i)%1
        station.speed,station.loopSpeed=.57+.41*q,1+i%2
        station.size,station.rise=3.3+3.3*q,12+3*q
    end
    stations.seed,stations.count,stations.geometry,stations.fall=seed,count,edge.geometryVersion,nil
    return stations
end

local function drawStation(edge,instance,s,face,i,station,seed,reduced,loop)
    local speed=loop and station.loopSpeed or station.speed
    local flight=s.flow*speed+station.stagger
    local cycle=floor(flight)
    if not allowStart(instance,i,cycle,seed) then return end
    local serial=reduced and 0 or loop and cycle%speed or cycle
    if A.sampleSnowFlight(station,seed,edge.salt+i*137,serial) then
        station.u=station.landing
        A.prepareFlightStation(edge.geom,face,station)
    end
    local phase=reduced and station.stagger or flight%1
    local drift=reduced and 0 or A.snowFlightOffset(station,phase,(s.frozenAir or s).windX)
    local envelope=reduced and .70 or min(1,phase/.17,(1-phase)/.17)
    return drawPose(edge,face,i,station.u+drift,station.asset,station.extent,station.rise*station.liftScale,
        phase,station.peak*envelope,serial,seed,station)
end

local function renderSnowfall(edge,s,fx,reduced,loop,instance)
    local g=edge.geom
    local face=g.groups.snow and "snow" or "top"
    local density=edge.profile.density
    local count=edge.effectSlots(g,face,19/density,floor(12*density+.5))
    if count==0 then return end
    local seed=s.fallSeed or s.seed
    local stations=flightStations(edge,seed,count)
    local extentFall=(s.frozenAir or s).fall
    if stations.fall~=s.fall or stations.fx~=fx or stations.extentFall~=extentFall then
        stations.fall,stations.fx,stations.visibleCount=s.fall,fx,0
        stations.extentFall=extentFall
        for i=1,count do
            local amount=A.smooth(s.fall*(count+1)-(i-1)*.86)
            if amount<=0 then break end
            local station=stations[i]
            station.extent,station.peak=station.size+extentFall,fx*amount*.98
            stations.visibleCount=i
        end
    end
    for i=1,stations.visibleCount do
        local r=drawStation(edge,instance,s,face,i,stations[i],seed,reduced,loop)
        if r then r.effectPass=instance.pass end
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
        edge.snowfallInstance=instance
    end
    local c=instance.context
    local seed=s.fallSeed or s.seed
    instance.frameLimit=floor(12*edge.profile.density+.5)
    local changed=c.profile~=edge.profile or c.state~=s or c.fx~=fx or c.loop~=loop or c.reduced~=db.reduced or c.fall~=s.fall
        or c.seed~=seed or c.windX~=s.windX or c.bearing~=edge.bearing or edge.swats~=nil or c.swatted
    c.profile=edge.profile
    c.now,c.clock,c.state,c.fx,c.reduced,c.loop=GetTime(),clock,s,fx,db.reduced,loop
    c.fall,c.seed,c.windX,c.bearing,c.swatted=s.fall,seed,s.windX,edge.bearing,edge.swats~=nil
    A.updateEffect(instance,c,changed)
end
