local _,A=...
local effects,salts,byChannel,byLayer={},{},{},{}
A.effects,A.effectChannels,A.effectLayers=effects,byChannel,byLayer
local channelOrder,activation={},{}
local scheduled,readyQueue={},{}
local registrationOrder,targetOrder={},{}
for i,key in ipairs(A.edgeKeys) do targetOrder[key]=i end
local revision=0

local function identifier(v)
    return type(v)=="string" and v:match("^[%a][%w_]*$")~=nil
end
-- Scalar material inputs available for change notifications. A new model
-- channel may be declared by its module before registering dependent effects.
local modelChannels={}
for key in ("seed episode kind age pattern snow wet dust frost rain rainSeed fall fallSeed blow blowSeed "..
    "wind windX windBearing mist mistSeed cold glow steam siteSteam condensation condenseRate charge "..
    "dew melt ice surfaceC climateMemory humidShield groundSand sandImpact sandGust sandTravel drift runoffActive"):gmatch("%S+") do
    modelChannels[key]=true
end
function A.registerEffectChannel(key)
    assert(identifier(key) and key~="flow","invalid material channel")
    modelChannels[key]=true
end

local function names(list)
    assert(type(list)=="table" and #list>0,"expected effect dependencies")
    local seen={}
    for _,v in ipairs(list) do
        assert(identifier(v) and not seen[v],"invalid effect dependency")
        seen[v]=true
    end
    return seen
end

function A.registerEffect(def)
    assert(identifier(def.id) and not effects[def.id],"duplicate or invalid effect id")
    assert(A.finite(def.salt) and def.salt%1==0 and not salts[def.salt],"duplicate or invalid effect salt")
    assert(def.layer=="edge","only edge effect modules are supported")
    assert(not def.key or targetOrder[def.key],"unknown edge target")
    assert(type(def.isActive)=="function" and type(def.update)=="function" and type(def.release)=="function")
    assert(def.cadence==nil or type(def.cadence)=="function" or A.renderIntervals[def.cadence]~=nil,"unknown effect cadence")
    local wakes=names(def.activation)
    local channels=names(def.channels)
    names(def.requires)
    assert(not def.key or A.moduleSalts[def.key],"unknown UI target")
    for key in pairs(channels) do assert(modelChannels[key],"unknown material channel: "..key) end
    for k in pairs(wakes) do
        assert(channels[k],"activation must be a subscribed channel")
    end
    assert(not channels.flow,"flow is a clock, not a notification channel")
    salts[def.salt],effects[def.id],activation[def]=def,def,wakes
    local layer=byLayer[def.layer] or {}
    byLayer[def.layer]=layer
    layer[#layer+1]=def
    registrationOrder[def]=#layer
    for _,key in ipairs(def.channels) do
        local list=byChannel[key]
        if not list then
            list={}
            byChannel[key]=list
            channelOrder[#channelOrder+1]=key
        end
        list[#list+1]=def
    end
    if def.id~="snowfall" then
        A.hasRegisteredEdgeEffects=true
        revision=revision+1
    end
end

function A.newEffectInstance(id,edge)
    return {definition=assert(effects[id]),edge=edge,geometry=edge.geom,pass=0,context={}}
end
local detachInstance
function A.releaseEffect(instance)
    if not instance or instance.released then return end
    instance.released=true
    instance.nextDue=nil
    if instance.family then detachInstance(instance) end
    instance.definition.release(instance)
end
function A.updateEffect(instance,context,changed)
    if instance.released then return end
    if changed or instance.nextDue and context.now>=instance.nextDue then
        local nextDue=instance.definition.update(instance,context)
        if not instance.released and A.finite(nextDue) then instance.nextDue=nextDue else instance.nextDue=nil end
    end
    return instance.nextDue
end

local function matches(edge,def)
    if def.key and def.key~=edge.key then return false end
    for _,face in ipairs(def.requires) do
        local group=edge.geom.groups[face]
        if not group or #group==0 then return false end
    end
    return true
end
-- Generic edge effects share a bounded set of parent-owned reusable regions.
-- Four places per potential target are reserved. Remaining places are shared.
local maxTextures,maxPerFrame,maxPerSecond=96,12,48
local allocated,shared,frameAt,frameStarts=0,0,nil,0
local history,head,used={},1,0
local waiting,needsRegion={},{}
local schedule

local function removeTicket(ticket)
    if not ticket or not ticket.queued then return end
    for i,job in ipairs(waiting) do
        if job==ticket then table.remove(waiting,i); break end
    end
    ticket.queued=nil
end
local function startAllowed(instance,index)
    local now=instance.context.now
    if frameAt~=now then frameAt,frameStarts=now,0 end
    while used>0 and now-history[head]>=1 do
        head=head%maxPerSecond+1
        used=used-1
    end
    local ticket=instance.tickets[index]
    if frameStarts>=maxPerFrame or used>=maxPerSecond or waiting[1] and waiting[1]~=ticket then
        if not ticket then ticket={}; instance.tickets[index]=ticket end
        ticket.pass=instance.pass
        if not ticket.queued then
            ticket.queued=true
            waiting[#waiting+1]=ticket
        end
        instance.retry=used>=maxPerSecond and history[head]+1 or now+.001
        return false
    end
    removeTicket(ticket)
    history[(head+used-1)%maxPerSecond+1]=now
    frameStarts,used=frameStarts+1,used+1
    return true
end

-- Called after clipping and alpha validation, immediately before texture
-- creation. Existing visible slots can change pose without another start.
function A.admitEffectRegion(instance,index,layer,add)
    local edge=instance.edge
    local group=edge.pool[instance.family]
    local current=group and group[index]
    if current then
        if not current.shown and not startAllowed(instance,index) then return false end
        if current.effectLayer~=layer and current.t.SetDrawLayer then current.t:SetDrawLayer("ARTWORK",layer) end
        if current.effectAdd~=add then current.t:SetBlendMode(add and "ADD" or "BLEND") end
        return true
    end
    local free=edge.effectFree
    local reuse
    for i=#free,1,-1 do
        local r=free[i]
        if r.effectLayer==layer or r.t.SetDrawLayer then reuse=i; break end
    end
    local count=edge.effectAllocated or 0
    local canAllocate=allocated<maxTextures and (count<4 or shared<maxTextures-4*#A.edgeKeys)
    if not reuse and not canAllocate then
        needsRegion[instance]=true
        removeTicket(instance.tickets[index])
        if A.countBenchmark then A.countBenchmark("Effect allocation limit",1) end
        return false
    end
    if not startAllowed(instance,index) then return false end
    if reuse then
        local r=table.remove(free,reuse)
        if r.effectLayer~=layer then r.t:SetDrawLayer("ARTWORK",layer) end
        r.t:SetBlendMode(add and "ADD" or "BLEND")
        group=group or {}
        edge.pool[instance.family]=group
        group[index]=r
    else
        edge.effectAllocated=count+1
        allocated=allocated+1
        if count>=4 then shared=shared+1 end
    end
    if A.countBenchmark then A.countBenchmark("Registered effect starts",1) end
    return true
end
local function cleanFamily(instance,all)
    local group=instance.edge.pool[instance.family]
    if not group then return end
    local freed
    for _,r in pairs(group) do
        if all or r.effectPass~=instance.pass then
            if r.shown then r.t:Hide(); r.shown=false end
            group[r.effectIndex]=nil
            local free=instance.edge.effectFree
            free[#free+1]=r
            freed=true
        end
    end
    if freed then
        local now=GetTime()
        for other in pairs(needsRegion) do
            if other.edge==instance.edge and not other.released then
                other.nextDue=math.min(now,other.nextDue or now)
                schedule(other)
            end
        end
    end
end
-- A module may redraw these indexed quads or leave its last complete pose
-- asleep. Prefixing the effect ID keeps cleanup separate from legacy passes.
local function put(instance,index,layer,asset,x,y,nx,ny,w,h,alpha,red,green,blue,add,flip)
    if instance.released or index<1 or index>12 or index%1~=0 then return end
    local r=instance.edge:effectQuad(instance.family,index,layer,asset,x,y,nx,ny,w,h,alpha,
        red,green,blue,add,flip,nil,nil,nil,nil,nil,instance)
    if r then r.effectPass,r.effectLayer,r.effectIndex,r.effectAdd=instance.pass,layer,index,add end
    return r
end
local function unschedule(instance)
    if not instance.scheduled then return end
    for i,job in ipairs(scheduled) do
        if job==instance then table.remove(scheduled,i); break end
    end
    instance.scheduled=nil
end
schedule=function(instance)
    if not instance.nextDue then unschedule(instance); return end
    if instance.scheduled then return end
    local target=targetOrder[instance.edge.key]
    local order=registrationOrder[instance.definition]
    local i=#scheduled
    while i>0 do
        local other=scheduled[i]
        local key=targetOrder[other.edge.key]
        if key<target or key==target and registrationOrder[other.definition]<order then break end
        scheduled[i+1]=other
        i=i-1
    end
    scheduled[i+1]=instance
    instance.scheduled=true
end
detachInstance=function(instance)
    needsRegion[instance]=nil
    for _,ticket in pairs(instance.tickets) do removeTicket(ticket) end
    unschedule(instance)
    local edge=instance.edge
    local binding=edge.effectBinding
    if binding and binding.instances[instance.definition]==instance then
        binding.instances[instance.definition]=nil
    end
    cleanFamily(instance,true)
    edge.effectFamilies[instance.family]=nil
end
function A.releaseEdgeEffects(edge)
    local binding=edge.effectBinding
    if binding then
        for _,def in ipairs(byLayer.edge) do A.releaseEffect(binding.instances[def]) end
        edge.effectBinding=nil
    end
end
local function cadenceOf(instance)
    local cadence=instance.definition.cadence
    local c=instance.context
    if type(cadence)=="function" then return cadence(c.state,c.geometry,c.db) end
    return cadence
end
local function run(instance,now,reason)
    local c=instance.context
    c.now,c.reason=now,reason
    c.flow=c.state.flow
    instance.lastUpdate=now
    instance.pass=instance.pass+1
    instance.retry=nil
    needsRegion[instance]=nil
    A.updateEffect(instance,c,true)
    if instance.definition.cadence and not instance.released then
        local cadence=cadenceOf(instance)
        instance.cadence=cadence
        local interval=A.renderInterval(cadence,A.runtime.simulationRate,A.runtime.effectRate,c.reduced)
        if interval then instance.nextDue=math.min(now+interval,instance.nextDue or math.huge) end
    end
    for _,ticket in pairs(instance.tickets) do
        if ticket.pass~=instance.pass then removeTicket(ticket) end
    end
    if instance.retry and not instance.released then
        instance.nextDue=math.min(instance.nextDue or instance.retry,instance.retry)
    end
    cleanFamily(instance,instance.released)
    schedule(instance)
end
local function queue(binding,def,wake)
    if not binding.eligible[def] or not wake and not binding.instances[def] then return end
    if binding.pending[def]==nil then
        binding.queue[#binding.queue+1]=def
        binding.pending[def]=false
    end
    if wake then binding.pending[def]=true end
end
local function subscribe(edge)
    local binding={revision=0,eligible={},values={},instances={},queue={},pending={}}
    edge.effectBinding=binding
    edge.effectFamilies=edge.effectFamilies or {}
    edge.effectFree=edge.effectFree or {}
    return binding
end
-- One snapshot per shared HUD paint. A newly bound or previously hidden edge
-- compares all its inputs against today's state on its first publication.
local sharedValues,changedChannels={},{}
local publication,publishing=0,nil
function A.beginEffectPublication(state)
    publication=publication+1
    publishing=state
    local n=0
    for _,key in ipairs(channelOrder) do
        if sharedValues[key]~=state[key] then
            sharedValues[key]=state[key]
            n=n+1
            changedChannels[n]=key
        end
    end
    for i=#changedChannels,n+1,-1 do changedChannels[i]=nil end
end
function A.endEffectPublication() publishing=nil end
function A.publishEdgeEffects(edge,state,db,clock,loop,now)
    if A.runtime.combat or InCombatLockdown and InCombatLockdown() then
        A.releaseEdgeEffects(edge)
        return
    end
    local binding=edge.effectBinding or subscribe(edge)
    local previous=binding.state
    if previous and previous~=state then
        A.releaseEdgeEffects(edge)
        binding=subscribe(edge)
    end
    local initial=not binding.state
    if binding.revision~=revision then
        for _,def in ipairs(byLayer.edge) do
            if def.id~="snowfall" and not binding.eligible[def] and matches(edge,def) then
                binding.eligible[def]=true
                queue(binding,def,true)
            end
        end
        binding.revision=revision
    end
    local channels=channelOrder
    if publishing==state and binding.publication==publication-1 then channels=changedChannels end
    binding.publication=publishing==state and publication or nil
    for _,key in ipairs(channels) do
        local value=state[key]
        if value~=binding.values[key] then
            binding.values[key]=value
            for _,def in ipairs(byChannel[key]) do queue(binding,def,activation[def][key]) end
        end
    end
    local options=binding.reduced~=db.reduced or binding.tier~=db.effekt or binding.brush~=db.wischen
        or binding.loop~=loop or binding.simulationRate~=A.runtime.simulationRate or binding.effectRate~=A.runtime.effectRate
    binding.state,binding.reduced,binding.tier,binding.brush,binding.loop=state,db.reduced,db.effekt,db.wischen,loop
    binding.simulationRate,binding.effectRate=A.runtime.simulationRate,A.runtime.effectRate
    if options then
        for _,def in ipairs(byLayer.edge) do queue(binding,def,true) end
    end
    for i=1,#binding.queue do
        local def=binding.queue[i]
        local check=binding.pending[def]
        binding.queue[i],binding.pending[def]=nil,nil
        local instance=binding.instances[def]
        if check and not def.isActive(state,edge.geom,db) then
            A.releaseEffect(instance)
        else
            if not instance then
                instance=A.newEffectInstance(def.id,edge)
                instance.family="effect/"..def.id
                instance.quad=put
                instance.tickets={}
                binding.instances[def]=instance
                edge.effectFamilies[instance.family]=true
            end
            local c=instance.context
            c.state,c.geometry,c.geometryVersion=state,edge.geom,edge.geometryVersion
            c.phases=A.runtime.effectPhases
            c.db,c.clock,c.loop,c.reduced=db,clock,loop,db.reduced
            -- Scalar changes accumulate in the shared material until the
            -- family's own sample. Attachment and class changes wake now.
            if not def.cadence or options or not instance.nextDue or instance.nextDue<=now
                or instance.cadence~=cadenceOf(instance) then
                run(instance,now,initial and "bind" or options and "options" or "material")
            end
        end
    end
    -- Deadline callbacks sample the last published material and the current
    -- playback clock, even between ordinary material draws.
    binding.clock,binding.publishedAt=clock,now
end

function A.nextEdgeEffectDue()
    local earliest
    for _,instance in ipairs(scheduled) do
        local due=instance.nextDue
        if due and (not earliest or due<earliest) then earliest=due end
    end
    return earliest
end
function A.runDueEdgeEffects(now)
    -- Snapshot only due jobs. Release or registration inside a callback may
    -- change the live list, but cannot skip or repeat another due instance.
    for _,instance in ipairs(scheduled) do
        if instance.nextDue and now>=instance.nextDue and instance.lastUpdate~=now then
            readyQueue[#readyQueue+1]=instance
        end
    end
    for i=1,#readyQueue do
        local instance=readyQueue[i]
        readyQueue[i]=nil
        local edge=instance.edge
        local binding=edge.effectBinding
        if binding and not instance.released then
            if not A.runtime.combat and not (InCombatLockdown and InCombatLockdown())
                and edge.active and edge:sourceVisible() and not edge:needsLayout() then
                local c=instance.context
                c.clock=binding.clock+(now-binding.publishedAt)*(A.runtime.effectRate or 1)
                run(instance,now,"deadline")
            else
                A.releaseEdgeEffects(edge)
            end
        end
    end
end
