local _, A = ...
local min,max,exp,abs=math.min,math.max,math.exp,math.abs
local known,enabled={},{}
for _,key in ipairs(A.edgeKeys) do
    if not A.lazyRunoff[key] then known[#known+1]=key; enabled[key]=true end
end
local empty={}
local capacity=9
local epsilon=.00015
A.poolRingLife=.88
local pendantCapacity=.27

-- Only travel times come from the layout. Wetness, frozen volume and trips
-- belong to the weather state, so hiding a frame or testing a demo cannot
-- recreate a rain puddle or discard a live one.
A.runoffTimes={}
function A.recordRunoffTimes(key,times)
    -- A segmented rail can receive rain, snow and dust on its measured lips.
    -- Start its corner simulation only if a real downhill route is found.
    if A.lazyRunoff[key] and not enabled[key] and (times[1] or times[2]) then
        known[#known+1]=key
        enabled[key]=true
    end
    A.runoffTimes[key]=times
end
local function newCorner(seed,key,id)
    local site=A.hash(seed,A.moduleSalts[key]+id*73)
    local round=key=="minimap" or key=="player" and id==1 or key=="target" and id==2
    local pool={}
    for i=1,capacity do pool[i]={} end
    return {packetPool=pool,packetSlot=0,waves={},waveA={},waveB={},side=id==1 and -1 or 1,round=round,site=site,grain=A.unit(site,19),
        fractureMass=.11+.10*A.unit(A.hash(site,113),505),
        bank=0,loose=0,feed=0,headIce=0,footSnow=0,pool=0,glaze=0,drift=0,driftSeed=site,
        sandToe=0,slipMass=0,slipP=1,slipScar=0,slipLoad=0,
        sandWet={0,0},sandRim={0,0},poolSediment=0,
        bankSeed=site,poolSeed=site,serial=0,outlet=0,icicle=0,iceCycle=1,tipWater=0,spill=0,drop=0,dropP=1,solidDrop=false,packets={}}
end
local function addPair(s,key)
    local pair={newCorner(s.seed,key,1),newCorner(s.seed,key,2)}
    s.runoff[key]=pair
    return pair
end
local function allocate(s,data)
    s.runoff={}
    s.runoffStep={arrivals={}}
    for _,key in ipairs(A.edgeKeys) do
        if enabled[key] or type(data)=="table" and type(data[key])=="table" then addPair(s,key) end
    end
    return s.runoff
end
local function startPair(s,key)
    -- A newly visible optional frame can appear after the model was primed.
    -- Its catchment starts with the shared film already on that surface.
    local pair=addPair(s,key)
    for id,c in ipairs(pair) do
        local wet=s.sites.wet[id]
        c.pool,c.glaze,c.poolSeed=wet.mass*.48,(wet.ice or 0)*.48,wet.shape
    end
    return pair
end
function A.wakeRunoff(s,key)
    if s and s.runoff then
        if not s.runoff[key] then startPair(s,key) end
        -- A dormant restored reservoir may be the last remaining material.
        -- Let the next solver step recompute its activity in the current air.
        s.runoffActive=max(s.runoffActive or 0,epsilon)
    end
end
function A.maxRunoffDrift(s)
    local peak=0
    for _,key in ipairs(known) do
        local pair=s.runoff[key]
        if pair then peak=max(peak,pair[1].drift,pair[2].drift) end
    end
    return peak
end
local function exchange(liquid,ice,step,room)
    local melted=ice*step.thaw
    local change=min(liquid*step.chill,room or liquid)-melted
    local vapor=melted*step.vaporShare
    return liquid-change-vapor,ice+change,vapor
end
-- A brush, an analytic loop or the solver can retire a packet. Only the
-- active list determines ownership, including a frozen bead kept for later.
local function takePacket(c)
    repeat
        c.packetSlot=c.packetSlot%capacity+1
        local row=c.packetPool[c.packetSlot]
        local used=false
        for i=1,#c.packets do
            if c.packets[i]==row then used=true; break end
        end
        if not used then return row end
    until false
end
local function send(c,s,snow,water)
    if #c.packets>=capacity then return false end
    c.serial=c.serial+1
    local shape=A.hash(s.pattern or s.seed,c.site%7919+c.serial*37)
    local b=takePacket(c)
    b.p,b.snow,b.water,b.ice,b.serial,b.shape=0,snow,water,0,c.serial,shape
    b.landingAge,b.steam,b.sediment=nil,nil,nil
    c.packets[#c.packets+1]=b
    return b
end
local function receive(c,water,ice,shape)
    if c.pool+c.glaze<epsilon and water+ice>0 then c.poolSeed=shape end
    c.pool=c.pool+water; c.glaze=c.glaze+ice
end
-- Atlas U beyond the furthest frozen tooth (including its antialias fringe)
-- in each FlowFreeze plate. The drop strikes both pooled shapes at U=.5.
local iceFront={{0,49/128,81/128,107/128,1},{0,41/128,58/128,75/128,1}}
function A.poolRippleSurface(c)
    if c.pool<.004 then return end
    if c.glaze==0 then return 0,0,0,1 end
    local phase=4*c.glaze/(c.pool+c.glaze)
    local stage=min(3,math.floor(phase))
    local front=iceFront[1+math.floor(A.unit(c.poolSeed,613)*2)]
    local left,right,mix=front[stage+1],front[stage+2],phase-stage
    if left>=.5 then return end
    return left,right,mix,right>=.5 and 1-mix or 1
end
local function impactStrength(c,b)
    if b.water<.003 or b.snow+b.ice>b.water then return end
    return min(1,math.sqrt(b.water/.13))*min(1,math.sqrt(c.pool/.1))*b.water/(b.water+b.ice+b.snow)
end
local function addRipple(c,b)
    local age=b.landingAge
    if not age or age>=A.poolRingLife then return end
    local strength=impactStrength(c,b)
    if not strength then return end
    local waves=c.waves
    local last=waves[#waves]
    -- Nearly simultaneous beads enter at the same point. Feed the first
    -- crest, retaining its age and the serial of the bead that started it.
    if last and last.age-age<.10 then
        last.strength=max(last.strength,strength)
        return
    end
    if #waves==2 then waves[1],waves[2]=waves[2],nil end
    local row=waves[1]==c.waveA and c.waveB or c.waveA
    row.age,row.strength,row.serial=age,strength,b.serial
    waves[#waves+1]=row
    c.ripples=waves
end
local function ageRipples(c,dt)
    local waves=c.ripples
    if not waves then return end
    for i=#waves,1,-1 do
        local event=waves[i]
        event.age=event.age+dt
        if event.age>=A.poolRingLife then table.remove(waves,i) end
    end
    if #waves==0 or not A.poolRippleSurface(c) then
        waves[1],waves[2],c.ripples=nil,nil,nil
    end
end
local function land(c,b,wet,defer)
    if wet then addRipple(c,b) end
    if defer then
        if not c.pendingShape then c.pendingShape=b.shape end
        c.pendingSnow=(c.pendingSnow or 0)+b.snow
        if b.water+b.ice>0 and not c.pendingWetShape then c.pendingWetShape=b.shape end
        c.pendingWater=(c.pendingWater or 0)+b.water
        c.pendingIce=(c.pendingIce or 0)+b.ice
        c.pendingSediment=(c.pendingSediment or 0)+(b.sediment or 0)
        c.pendingSteam=max(c.pendingSteam or 0,b.steam or 0)
        return
    end
    c.footSnow=c.footSnow+b.snow
    receive(c,b.water,b.ice,b.shape)
    c.poolSediment=c.poolSediment+(b.sediment or 0)
    if b.steam then c.footSteam=max(c.footSteam or 0,b.steam) end
end
local function settleArrivals(c)
    if not c.pendingShape then return end
    c.footSnow=c.footSnow+c.pendingSnow
    receive(c,c.pendingWater,c.pendingIce,c.pendingWetShape or c.pendingShape)
    c.poolSediment=c.poolSediment+c.pendingSediment
    if c.pendingSteam>0 then c.footSteam=max(c.footSteam or 0,c.pendingSteam) end
    c.pendingShape,c.pendingWetShape,c.pendingSnow,c.pendingWater,c.pendingIce,c.pendingSediment,c.pendingSteam=nil,nil,nil,nil,nil,nil,nil
end
local function earlier(a,b)
    local left,right=a.landingAge or 0,b.landingAge or 0
    if left==right then return a.serial<b.serial end
    return left>right
end
local function downhill(c,seconds,step,dt,motionOnly)
    local peak=0
    if dt>0 then ageRipples(c,dt) end
    local first,group
    for i=#c.packets,1,-1 do
        local b=c.packets[i]
        if not motionOnly then
            local melted=b.snow*step.melt
            local snowVapor=melted*step.vaporShare
            b.snow=b.snow-melted
            local iceVapor
            b.water,b.ice,iceVapor=exchange(b.water+melted-snowVapor,b.ice,step)
            local filmVapor=b.water*step.packetEvap
            b.water=b.water-filmVapor
            b.steam=A.steamLevel(b.steam,snowVapor+iceVapor+filmVapor,step.dt)
        end
        local mass=b.snow+b.water+b.ice
        -- A frozen bead adheres at its current position. It resumes the same
        -- downhill path as liquid on thaw. Snow clumps creep more slowly.
        local mobility=(b.water+.69*b.snow)/max(epsilon,mass)
        local before=b.p
        if mobility>.017 then b.p=b.p+dt*mobility/seconds end
        if b.p>=1 then
            if before<1 then b.landingAge=dt*(b.p-1)/(b.p-before) end
            if first then
                if not group then group=step.arrivals; group[1]=first end
                group[#group+1]=b
            else first=b end
            table.remove(c.packets,i)
        elseif not motionOnly and mass<epsilon and step.visible>0 and not b.steam then
            table.remove(c.packets,i)
        else
            peak=max(peak,b.steam or 0)
        end
    end
    -- Only a preceding arrival can wet bare metal for a later impact. Most
    -- steps deliver at most one bead and need no scratch list or sorting.
    if group then
        table.sort(group,earlier)
        local previous,wet
        for i=1,#group do
            local b=group[i]
            local age=b.landingAge or 0
            if not previous or previous-age>.000001 then previous,wet=age,A.poolRippleSurface(c) end
            land(c,b,wet,motionOnly)
            group[i]=nil
        end
    elseif first then
        land(c,first,A.poolRippleSurface(c),motionOnly)
    end
    return peak
end

-- drift is the whole corner inventory. The travelling grains, deposited
-- apron and two bonded spots are disjoint shares. The rest is loose dune.
-- The scar records missing relief and the load records fresh lee-side
-- loading since the previous slip. A drying rim records recent evaporation.
function A.scaleSand(c,keep,bondKeep)
    bondKeep=bondKeep or keep
    for i=1,2 do
        c.sandWet[i]=c.sandWet[i]*bondKeep
        c.sandRim[i]=c.sandRim[i]*keep
    end
    if c.furrow then A.scaleFurrow(c.furrow,keep) end
    c.sandToe=c.sandToe*keep
    c.slipMass=c.slipMass*keep
    c.slipScar=c.slipScar*keep
    c.slipLoad=c.slipLoad*keep
    if c.slipMass==0 then c.slipP=1 end
end
-- Both damp spots live in the stationary footprint. These fractions also
-- size the alpha of their two separately painted patches.
A.sandPatchShare={.26,.22}
local function dampenSand(c,contact,step)
    if c.drift==0 or contact==0 and c.sandWet[1]+c.sandWet[2]+c.sandRim[1]+c.sandRim[2]==0 then return contact end
    local body=max(0,c.drift-c.sandToe-c.slipMass)
    local first=A.unit(c.driftSeed,193)<.5 and 1 or 2
    local cap=body*A.sandPatchShare[first]
    local before=c.sandWet[first]/max(.000001,cap)
    local available=contact
    for n=1,2 do
        local i=n==1 and first or 3-first
        local mass=c.sandWet[i]
        -- The exposed flank catches the first drops. Its neighbour wets
        -- more slowly as the first patch begins to saturate.
        local wetted=body*A.sandPatchShare[i]-mass
        local rate=n==1 and 23 or 16*A.smooth((before-.21)/.62)
        local added=min(available/.08,max(0,wetted)*(1-exp(-rate*contact)))
        local dried=mass*step.sandDry
        c.sandWet[i]=mass+added-dried
        c.sandRim[i]=max(0,c.sandRim[i]*step.rimKeep+dried-added)
        if c.sandWet[i]<.000002 then c.sandWet[i]=0 end
        if c.sandRim[i]<.000002 then c.sandRim[i]=0 end
        available=available-.08*added
    end
    -- A small free edge sloughs around the first clinging spot. The wet
    -- grains remain in that spot through the entire descent.
    if c.slipMass==0 and c.drift>.32 and cap>epsilon and before<.22 and c.sandWet[first]>=.22*cap then
        local loose=max(0,body-c.sandWet[1]-c.sandWet[2])
        c.slipMass=.095*loose
        c.slipP,c.slipScar=0,min(body,c.slipScar+c.slipMass)
        c.slipLoad=max(0,c.slipLoad-c.slipMass)
    end
    c.slipLoad=min(c.slipLoad,max(0,c.drift-c.sandToe-c.slipMass-c.sandWet[1]-c.sandWet[2]))
    return available
end
local function scourSand(c,b,rain)
    local bonded=c.sandWet[1]+c.sandWet[2]
    if bonded<=0 then return end
    local body=c.drift-c.sandToe-c.slipMass
    local saturation=min(1,bonded/max(.000001,.15*body))
    -- Shear acts only when water actually leaves the catchment. A small
    -- discharge carries loose fines first; a sustained flow can scour a
    -- bonded patch. The parcel receives exactly the debited inventory.
    local shear=b.water*(.36+6.6*min(1,rain)^1.55)*saturation
    local keep,bondKeep=exp(-shear),exp(-.67*shear)
    local before=c.drift
    c.drift=(before-bonded)*keep+bonded*bondKeep
    A.scaleSand(c,keep,bondKeep)
    b.sediment=before-c.drift
end
local function slideSand(c,dt,material)
    if c.slipMass>0 then
        c.slipP=min(1,c.slipP+dt/(1.05+.31*c.grain))
        if material and c.slipP==1 then
            c.sandToe=c.sandToe+c.slipMass
            c.slipMass=0
        end
    end
end
local function avalanche(c,step,sheltered,incoming)
    slideSand(c,step.motion,true)
    c.slipScar=max(0,c.slipScar-.38*incoming)
    if not (step.drySand and sheltered and c.headIce+c.bank<.055) then return end
    local crest=max(0,c.drift-c.sandToe-c.slipMass-c.sandWet[1]-c.sandWet[2])
    c.slipLoad=min(crest,c.slipLoad+incoming)
    if c.slipMass>0 or c.drift<.42+.035*c.grain or crest<.31+.045*c.grain
        or c.slipLoad<step.breakLoad+.045*c.grain then return end
    c.slipMass=crest*(.16+.045*c.grain)
    c.slipP,c.slipScar,c.slipLoad=0,c.slipMass,0
end

local function fall(c,dt,material)
    if c.dropP<1 then c.dropP=min(1,c.dropP+dt/(.43+.23*c.grain)) end
    if material and c.dropP>=1 and c.drop>0 then
        if c.iceDrop then c.iceCycle=c.iceCycle+1 end
        c.drop,c.tipOrigin,c.iceDrop,c.dropPack,c.dropCycle=0,nil,nil,nil,nil
    end
end
local function settleSand(c,s,step)
    if step.groundGrains+step.flyingGrains==0 and c.drift==0 then return end
    local sheltered=c.side==step.sandSide
    local grain=.84+.30*c.grain
    local rate=step.sandLoss+(sheltered and 0 or .060*s.sandImpact)
    local supply=0
    -- Grains carried past the upwind lip settle in its wake. Strong winds
    -- deliver more sand and can build a deeper slip face before grains spill.
    local capacity=step.carryDepth*(sheltered and 1 or .22)
    if c.drift<capacity then
        local capture=step.flyingGrains*grain*(sheltered and 1 or .4)
        supply=capture*capacity
        rate=rate+capture
    end
    local flying=supply
    -- Quiet desert air feeds only a shallow pocket. Once the storm has built
    -- past that depth, ground sand stops arriving and the existing dune rests.
    local ground=step.groundGrains*grain*(sheltered and 1 or .24)
    local packing=ground+.023
    if ground>packing*c.drift then
        supply=supply+ground
        rate=rate+packing
    end
    if c.drift==0 and supply>0 then
        local origin=s.sandImpact>0 and s.blowSeed or s.pattern
        c.driftSeed=A.hash(origin or s.seed,c.site%7919)
    end
    local before=c.drift
    c.drift=A.approach(before,supply/rate,rate,step.dt)
    if supply==0 and c.drift<epsilon then c.drift=0 end
    -- Integrate the same old-grain loss as the existing inventory equation.
    -- New capture fills the crest. It can therefore refill the actual notch
    -- even when incoming sand and erosion leave the total mass unchanged.
    local keep=before>0 and min(c.drift/before,exp(-rate*step.dt)) or 0
    local bonded=c.sandWet[1]+c.sandWet[2]
    local bondKeep=bonded>0 and exp(-.18*rate*step.dt) or keep
    local retained=(before-bonded)*keep+bonded*bondKeep
    c.drift=min(1,c.drift+bonded*(bondKeep-keep))
    A.scaleSand(c,keep,bondKeep)
    local incoming=max(0,c.drift-retained)
    if c.furrow then incoming=A.refillFurrow(c,incoming,supply>0 and flying/supply or 0,step) end
    avalanche(c,step,sheltered,incoming)
end

-- Frozen droplets accrete at the exposed lip, and suspended runoff freezes
-- there too. On warming, melt gathers at the existing tip before steaming.
local function pendant(c,step,rime)
    if c.iceDrop then return end
    -- A cold exposed lip also collects frozen cloud droplets. Its small
    -- catchment varies per corner and stops growing when the air dries.
    local accreted=rime*(.009+.012*c.grain)
    c.icicle=min(pendantCapacity,c.icicle+accreted)
    if c.icicle+c.tipWater==0 and (step.chill==0 or c.outlet==0) and not c.tipSteam then return end
    local frozen=min(c.outlet*step.chill,max(0,pendantCapacity-c.icicle))
    c.outlet=c.outlet-frozen
    local refrozen=min(c.tipWater*step.chill,max(0,pendantCapacity-c.icicle-frozen))
    local melt=c.icicle*step.tipThaw
    if melt>0 and c.icicle-melt<.00008 then melt=c.icicle end
    local vapor=0
    if c.tipWater>0 then
        vapor=melt*step.vaporShare
    end
    local evaporation=(c.tipWater-refrozen)*(1-step.filmDry)
    c.icicle=c.icicle+frozen+refrozen-melt
    if melt>0 and c.icicle==0 then c.thawedHook=true end
    c.tipWater=c.tipWater-refrozen-evaporation+melt-vapor
    -- The tip has a much smaller exposed area than a whole collecting basin.
    c.tipSteam=A.steamLevel(c.tipSteam,(vapor+evaporation*step.visible)*4,step.dt)
end

local function iceRelease(c,pack)
    if c.icicle>=c.fractureMass then
        c.drop,c.icicle=c.icicle,0
        c.iceDrop,c.solidDrop,c.dropP,c.thawedHook=true,true,0,nil
    elseif c.tipWater>.0035+.001*c.grain or c.icicle==0 and c.tipWater>.00008 then
        c.drop=c.tipWater*(c.icicle>0 and .75 or 1)
        c.tipWater=c.tipWater-c.drop
        c.tipOrigin,c.solidDrop,c.dropP=c.icicle,false,0
    else return false end
    c.dropPack,c.dropCycle=pack,c.iceCycle
    return true
end
local function retireThawedHook(c)
    if c.thawedHook and c.icicle==0 and c.tipWater<=.00008 and c.outlet<=.00008 then
        c.iceCycle,c.thawedHook=c.iceCycle+1,nil
    end
end
local function newTributary(site,lane)
    site=A.hash(site,lane*359)
    return {site=site,grain=A.unit(site,19),fractureMass=.095+.078*A.unit(site,505),
        iceCycle=1,icicle=0,tipWater=0,outlet=0,drop=0,dropP=1}
end
local function tributaries(c,step,pack,rain)
    local count=step.extraIcicles
    local branches=c.iceBranches
    if count==0 and not branches then return 0,0 end
    if not branches then branches={}; c.iceBranches=branches end
    local amount,steam,moving=0,0,false
    for i=1,max(count,#branches) do
        local b=branches[i]
        if not b then b=newTributary(c.site,i); branches[i]=b end
        -- Extra cold catchments receive part of the direct lip rain. They
        -- keep their ice, tip water and flights when the supply subsides.
        local share=i<=count and rain*.20 or 0
        c.outlet=c.outlet-share
        b.outlet=b.outlet+share
        pendant(b,step,i<=count and step.rime*(1-i*.15) or 0)
        b.outlet=b.outlet*step.filmDry
        fall(b,step.motion,true)
        if b.drop==0 and not iceRelease(b,pack) and b.outlet>.075+.025*b.grain then
            b.drop=min(.16,b.outlet)
            b.outlet=b.outlet-b.drop
            b.tipOrigin,b.dropCycle,b.dropPack,b.solidDrop,b.dropP=0,b.iceCycle,pack,false,0
        end
        retireThawedHook(b)
        steam=max(steam,b.tipSteam or 0)
        amount=amount+b.outlet+b.icicle+b.tipWater+b.drop
        moving=moving or b.drop>0
    end
    c.movingIcicles=moving or nil
    return amount,steam
end

local function advanceCorner(c,s,step,seconds,round)
    local dt=step.dt; local grain=c.grain
    settleArrivals(c)
    local lee=.5+.5*c.side*s.windX/max(.18,s.wind,abs(s.windX))
    settleSand(c,s,step)
    local incoming=min(max(0,1.15-c.bank),s.fall*(.050+.089*lee)*(.91+.17*grain)*dt)
    local intake=incoming*step.sticking
    local contactMelt=incoming-intake
    if c.bank==0 and intake>0 then c.bankSeed=A.hash(s.fallSeed or s.pattern or s.seed,c.site%7919+37*c.serial) end
    local melted=c.bank*step.melt
    local headVapor=(melted+contactMelt)*step.vaporShare
    c.bank=c.bank-melted+intake
    -- Once a rim is plugged by ice, the local film can retain only its
    -- surface capacity. Additional precipitation leaves the supported edge.
    -- Sheltered shoulders collect a thin film. A smaller exposed area on the
    -- underside of the lip feeds the hanging drop from the same humid air.
    local condensed=step.condense*dt
    local rainfall=s.rain*(.115+.043*grain+.032*lee)*dt
    local lipRain=step.chill>0 and rainfall*(.05+.03*grain) or 0
    local contact=melted+contactMelt-headVapor+rainfall-lipRain
    c.feed=min(.82,c.feed+dampenSand(c,contact,step)+condensed*(.006+.006*grain))
    if c.furrow then A.fitFurrow(c) end
    c.outlet=c.outlet+condensed*(.0025+.006*grain)+lipRain
    local iceVapor
    c.feed,c.headIce,iceVapor=exchange(c.feed,c.headIce,step,max(0,.69+.16*grain-c.headIce))
    headVapor=headVapor+iceVapor
    -- On a curved shoulder there is continuous granular runoff even below
    -- the breakaway load. It comes out of the bank that the player sees.
    if round and c.bank>.075 then
        local creep=min(c.bank-.075,c.bank*(.019+.038*c.bank)*dt)
        c.bank=c.bank-creep; c.loose=c.loose+creep
    end
    if c.bank>.21 then
        if c.crustSeed~=c.bankSeed then
            c.crustSeed=c.bankSeed
            c.crustVariation=.14*A.unit(c.bankSeed,139)
        end
        local crust=(round and .21 or .30)+c.crustVariation+.095*lee+.09*(s.cold or 0)
        if c.bank>crust then
            local slab=send(c,s,c.bank,0)
            if slab then slab.shape=c.bankSeed; c.bank=0 end
        end
    end
    if c.loose>.043+.020*grain and send(c,s,c.loose,0) then c.loose=0 end
    if c.feed>.095+.073*grain then
        local bead=min(c.feed,.135+.063*grain)
        local packet=send(c,s,0,bead)
        if packet then
            c.feed=c.feed-bead
            scourSand(c,packet,s.rain)
        end
    end
    local oldFeed=c.feed
    c.feed=c.feed*step.filmDry
    headVapor=headVapor+(oldFeed-c.feed)*step.visible
    local movingSteam=downhill(c,seconds,step,step.motion)
    local bottomMelt=c.footSnow*step.melt
    local footVapor=bottomMelt*step.vaporShare
    c.footSnow=c.footSnow-bottomMelt
    receive(c,bottomMelt-footVapor,0,c.bankSeed)
    local oldIce=c.glaze
    c.pool,c.glaze,iceVapor=exchange(c.pool,c.glaze,step,max(0,.87+.18*grain-c.glaze))
    footVapor=footVapor+iceVapor
    -- The outer skin of the frozen meniscus overhangs its basin. On thaw
    -- that fraction drains off the lip; the sheltered part stays pooled.
    local thawDrip=max(0,oldIce-c.glaze-iceVapor)*(.38+.17*grain)
    c.pool=c.pool-thawDrip; c.outlet=c.outlet+thawDrip
    local oldPool=c.pool
    c.pool=c.pool*step.poolDry
    footVapor=footVapor+(oldPool-c.pool)*step.visible
    -- Surface tension retains a shallow basin at the receiving lip. Only
    -- overflow contributes to the hanging drop. A snow pocket can spill too.
    local escape=max(0,c.pool-(.44+.24*grain))*step.drain
    if escape>0 then c.poolSediment=c.poolSediment*(1-escape/(c.pool+c.glaze)) end
    if c.pool+c.glaze<epsilon then
        c.poolSediment=c.poolSediment*exp(-dt*(.20+.28*s.sandImpact))
        if c.poolSediment<epsilon then c.poolSediment=0 end
    end
    c.pool=c.pool-escape; c.outlet=c.outlet+escape
    local branchMass,branchSteam=tributaries(c,step,s.snowPack,lipRain)
    pendant(c,step,step.rime)
    local spill=max(0,c.footSnow-(.42+.18*lee))*step.drain
    c.footSnow=c.footSnow-spill; c.spill=c.spill+spill
    local oldOutlet=c.outlet
    c.outlet=c.outlet*step.filmDry
    footVapor=footVapor+(oldOutlet-c.outlet)*step.visible
    fall(c,step.motion,true)
    if c.drop==0 and not iceRelease(c,s.snowPack) then
        if c.spill>.085 then
            c.drop=min(.21,c.spill); c.spill=c.spill-c.drop; c.solidDrop=true; c.dropP=0
        elseif c.outlet>.075+.025*grain then
            c.drop=min(.16,c.outlet); c.outlet=c.outlet-c.drop; c.solidDrop=false; c.dropP=0
        end
    end
    retireThawedHook(c)
    -- Sub-threshold remnants at the lip still dry or melt between episodes.
    local powderMelt=(c.loose+c.spill)*step.melt
    headVapor=headVapor+c.loose*step.melt*step.vaporShare
    footVapor=footVapor+c.spill*step.melt*step.vaporShare
    c.loose=c.loose*(1-step.melt); c.spill=c.spill*(1-step.melt)
    c.outlet=c.outlet+powderMelt*(1-step.vaporShare)
    c.headSteam=A.steamLevel(c.headSteam,headVapor,dt)
    c.footSteam=A.steamLevel(c.footSteam,footVapor,dt)
    if c.bank<epsilon and intake==0 then c.bank=0 end
    if c.pool+c.glaze<epsilon then c.pool,c.glaze=0,0 end
    local steam=max(movingSteam,branchSteam,c.headSteam or 0,c.footSteam or 0,c.tipSteam or 0)
    c.branchActive=branchMass+branchSteam>0 or nil
    return c.bank+c.loose+c.footSnow+c.feed+c.headIce+c.pool+c.glaze+c.outlet+c.icicle+c.tipWater+c.spill+c.drop+#c.packets+steam+c.poolSediment+branchMass,steam
end

-- Only an exactly empty, motionless corner may skip the solver. Check the
-- model's own inventory each outer step: restores, brushing and optional
-- layouts can change a corner independently of the current weather.
local function hasRouteWork(c)
    return c.bank~=0 or c.loose~=0 or c.feed~=0 or c.headIce~=0 or c.footSnow~=0
        or c.pool~=0 or c.glaze~=0 or c.outlet~=0 or c.icicle~=0 or c.tipWater~=0
        or c.spill~=0 or c.drop~=0 or c.dropP<1 or #c.packets>0 or c.poolSediment~=0
        or c.drift~=0 or c.furrow or c.ripples or c.headSteam or c.footSteam or c.tipSteam or c.pendingShape or c.branchActive
end

local function routeSeconds(key,c,id)
    local times=A.runoffTimes[key]
    local round=c.round
    if times and times.uiShape then round=times.uiShape=="round" end
    return times and times[id] or (round and 5.3 or 3.1)
end

-- A new target gets new receivers. Any trips that already belong to the
-- old target can finish against that corner's original route and reservoir.
function A.retireTargetRunoff(s)
    local pair=s and s.runoff and s.runoff.target
    if not pair then return end
    for id,c in ipairs(pair) do
        if #c.packets>0 or c.pendingShape or c.slipMass>0 then
            local retired=s.retiredCorners or {}
            s.retiredCorners=retired
            c.tripSeconds=routeSeconds("target",c,id)
            retired[#retired+1]=c
        end
    end
    addPair(s,"target")
end
local function advanceRetired(s,dt,material)
    local retired=s.retiredCorners
    if not retired then return end
    for i=#retired,1,-1 do
        local c=retired[i]
        if material then settleArrivals(c) end
        if #c.packets>0 then downhill(c,c.tripSeconds,s.runoffStep,dt,not material) end
        if c.slipMass>0 then slideSand(c,dt,material) end
        if #c.packets==0 and not c.pendingShape and c.slipMass==0 then table.remove(retired,i) end
    end
    if #retired==0 then s.retiredCorners=nil end
end
function A.advanceRunoffMotion(s,dt)
    for _,key in ipairs(known) do
        local pair=s.runoff[key]
        if pair then
            for id,c in ipairs(pair) do
                if #c.packets>0 or c.ripples then downhill(c,routeSeconds(key,c,id),s.runoffStep,dt,true) end
                if c.dropP<1 then fall(c,dt,false) end
                if c.movingIcicles then
                    local moving=false
                    for _,b in ipairs(c.iceBranches) do
                        if b.dropP<1 then fall(b,dt,false) end
                        moving=moving or b.dropP<1
                    end
                    c.movingIcicles=moving or nil
                end
                if c.slipMass>0 then slideSand(c,dt,false) end
            end
        end
    end
    advanceRetired(s,dt,false)
end

function A.advanceRunoff(s,dt,sun,visible,vaporShare,rime,materialOnly)
    if dt<=0 then return end
    s.steam=s.siteSteam or 0
    local cold=s.cold or 0
    local condense=s.condenseRate or 0
    local impact,ground=s.sandImpact,s.groundSand or 0
    if (s.runoffActive or 0)<epsilon and s.drift==0 and s.fall+s.rain+cold+condense+impact+ground<epsilon and not s.retiredCorners then return end
    local net=s.runoff or allocate(s)
    -- A suspended client can return hours in one update. Settling the last
    -- minute at the reported conditions bounds both work and transient mass.
    local span=min(dt,60)
    local n=min(16,math.ceil(span/.3))
    if A.countBenchmark then A.countBenchmark("Runoff substeps",n) end
    local d=span/n
    local freeze=max(0,(cold-.34)/.66)
    local warmth=max(0,(.58-cold)/.58)
    local heat,dryingHeat,sticking=0,0,1
    if s.surfaceC then
        freeze,warmth,heat,dryingHeat,sticking=A.surfaceFactors(s.surfaceC,s.climateMemory,freeze,warmth)
    end
    local rainShield=1-.85*s.rain
    local humidity=s.humidShield or 0
    if not visible then
        visible,vaporShare=A.forgeVapor(s.surfaceC)
        visible,vaporShare=visible*(1-humidity),vaporShare*(1-humidity)
    end
    local dryness=1-.93*humidity
    local bearing=s.windBearing or 1
    if impact>0 and abs(s.windX)>.001 then bearing=s.windX end
    local step=s.runoffStep
    step.motion=materialOnly and 0 or d
    step.dt,step.sticking,step.condense,step.rime=d,sticking,condense,d*(rime or 0)
    step.groundGrains,step.flyingGrains=.0085*ground*(1-min(1,s.rain))^2,.215*impact
    step.carryDepth,step.sandLoss=.20+.80*s.blow,.012
    step.sandDry=1-exp(-d*(.20+.30*sun+.13*dryingHeat)*dryness*max(0,1-s.rain/.18))
    step.rimKeep=exp(-d*(.31+.12*sun+1.6*s.rain))
    step.sandSide,step.sandMoving=bearing<0 and -1 or 1,impact>.0001 and abs(s.windX)>.001
    step.drySand,step.breakLoad=s.kind=="sand" and impact>.075 and s.rain+s.fall<.035,.29+.14*s.blow
    step.visible,step.vaporShare,step.packetEvap=visible,vaporShare,1-exp(-d*.11*visible)
    step.chill=1-exp(-d*.34*freeze)
    local iceSupply=max(rime or 0,s.rain*freeze,s.fall*freeze)
    step.extraIcicles=iceSupply>.65 and 2 or iceSupply>.30 and 1 or 0
    step.tipThaw=1-exp(-d*((.055+.065*sun+.045*s.rain)*warmth+.066*heat))
    step.thaw=1-exp(-d*(.105+.25*sun+.06*s.rain)*warmth-d*.13*heat)
    step.melt=1-exp(-d*(.012+.145*sun+.066*s.rain)*warmth-d*.070*heat)
    step.poolDry=exp((-d*(.008+.040*sun)*warmth*rainShield-d*.032*dryingHeat*rainShield)*dryness)
    step.filmDry=exp((-d*(.027+.066*sun)*warmth-d*.046*dryingHeat)*dryness)
    step.drain=1-exp(-1.6*d)
    local forced=s.fall>0 or s.rain>0 or condense>0 or step.rime>0
        or step.flyingGrains>0 or step.groundGrains>0
    local total,peak,drift,solved=0,0,0,0
    -- Routes exchange no material with one another. Keep the original inner
    -- step size and ordering within each corner, selecting active routes once.
    for _,key in ipairs(known) do
        local times=A.runoffTimes[key]
        for id,c in ipairs(net[key] or startPair(s,key)) do
            if forced or hasRouteWork(c) then
                local round=c.round
                if times and times.uiShape then round=times.uiShape=="round" end
                local seconds=times and times[id] or (round and 5.3 or 3.1)
                local active,steam
                for i=1,n do active,steam=advanceCorner(c,s,step,seconds,round) end
                total=total+active
                peak=max(peak,steam)
                drift=max(drift,c.drift)
                solved=solved+n
            end
        end
    end
    if A.countBenchmark then A.countBenchmark("Runoff corner steps",solved) end
    if s.retiredCorners then
        for i=1,n do advanceRetired(s,step.motion,true) end
    end
    s.runoffActive=total
    s.steam=max(s.steam,peak)
    s.drift=drift
end

local scalars={"bank","loose","feed","headIce","footSnow","pool","glaze","outlet","spill","drop","dropP","dropPack",
    "bankSeed","poolSeed","serial","headSteam","footSteam","drift","driftSeed","sandToe","slipMass","slipP","slipScar","slipLoad","poolSediment","icicle","tipWater","tipSteam","tipOrigin"}
local fractions={dropPack=true,tipSteam=true,dropP=true,headSteam=true,footSteam=true,drift=true,sandToe=true,slipMass=true,slipP=true,slipScar=true,slipLoad=true}
local identifiers={serial=true,bankSeed=true,poolSeed=true,driftSeed=true}
local parcelFields={"p","snow","water","ice","serial","shape","steam","sediment"}
local iceFields={"icicle","tipWater","tipSteam","outlet","drop","dropP","dropPack","tipOrigin","iceDrop","solidDrop"}
local function saveHook(c,saved)
    saved.iceCycle,saved.dropCycle,saved.thawedHook=c.iceCycle,c.dropCycle,c.thawedHook
end
local function saveCorner(c)
    local saved={packets={},solidDrop=c.solidDrop,iceDrop=c.iceDrop,sandWet={c.sandWet[1],c.sandWet[2]},sandRim={c.sandRim[1],c.sandRim[2]}}
    for _,k in ipairs(scalars) do saved[k]=c[k] end
    saveHook(c,saved)
    if c.iceBranches then
        saved.iceBranches={}
        for i,b in ipairs(c.iceBranches) do
            local row={}
            for _,k in ipairs(iceFields) do row[k]=b[k] end
            saveHook(b,row)
            saved.iceBranches[i]=row
        end
    end
    if c.pendingShape then
        saved.landing={c.pendingShape,c.pendingSnow,c.pendingWater,c.pendingIce,c.pendingSediment,c.pendingSteam,c.pendingWetShape}
    end
    if c.furrow then saved.furrow=A.copyFurrow(c.furrow) end
    for i,b in ipairs(c.packets) do
        local packet={}
        for _,k in ipairs(parcelFields) do packet[k]=b[k] end
        saved.packets[i]=packet
    end
    return saved
end
function A.saveRunoff(s)
    if not s.runoff then return end
    local data={}
    for key,pair in pairs(s.runoff) do
        data[key]={}
        for id,c in ipairs(pair) do data[key][id]=saveCorner(c) end
    end
    if s.retiredCorners then
        data.retired={}
        for i,c in ipairs(s.retiredCorners) do
            local saved=saveCorner(c)
            saved.tripSeconds,saved.side=c.tripSeconds,c.side
            data.retired[i]=saved
        end
    end
    return data
end
local function bounded(v,ceiling)
    return A.finite(v) and v>=0 and v<=ceiling
end
local function restoreHook(c,v)
    -- Older saves attach their current ice to the historical outlet until
    -- it breaks or thaws. Their following generation uses the seeded hooks.
    c.iceCycle=bounded(v.iceCycle,2147483647) and math.floor(v.iceCycle) or 0
    if c.drop>0 then
        c.dropCycle=bounded(v.dropCycle,2147483647) and math.floor(v.dropCycle) or c.iceCycle
    end
    c.thawedHook=v.thawedHook==true or nil
end
local function restoreCorner(s,c,v,enabled)
    for _,k in ipairs(scalars) do
        local limit=identifiers[k] and 2147483647 or (fractions[k] and 1 or 12)
        if k=="icicle" or k=="tipOrigin" or k=="tipWater" then limit=pendantCapacity end
        if bounded(v[k],limit) then c[k]=v[k] end
    end
    c.sandToe=min(c.drift,c.sandToe)
    c.slipMass=min(c.drift-c.sandToe,c.slipMass)
    c.slipScar=min(c.drift,c.slipScar)
    c.slipLoad=min(c.drift-c.sandToe-c.slipMass,c.slipLoad)
    if c.slipMass==0 then c.slipP=1 end
    local body=max(0,c.drift-c.sandToe-c.slipMass)
    local loose=body
    for i=1,2 do
        local bond=type(v.sandWet)=="table" and v.sandWet[i]
        local rim=type(v.sandRim)=="table" and v.sandRim[i]
        if bounded(bond,1) then c.sandWet[i]=min(bond,loose); loose=loose-c.sandWet[i] end
        if bounded(rim,1) then c.sandRim[i]=min(rim,body) end
    end
    c.slipLoad=min(c.slipLoad,loose)
    if v.furrow then A.loadFurrow(c,v.furrow) end
    c.solidDrop=v.solidDrop==true
    local landing=v.landing
    if type(landing)=="table" and bounded(landing[1],2147483647) and bounded(landing[2],36)
        and bounded(landing[3],36) and bounded(landing[4],36) and bounded(landing[5],9)
        and bounded(landing[6],1) then
        c.pendingShape,c.pendingSnow,c.pendingWater,c.pendingIce,c.pendingSediment,c.pendingSteam=unpack(landing,1,6)
        if bounded(landing[7],2147483647) then c.pendingWetShape=landing[7] end
    end
    if c.solidDrop and c.drop>0 and c.drop<=pendantCapacity and v.iceDrop==true then c.iceDrop=true end
    if c.drop==0 or c.dropP>=1 or c.solidDrop then c.tipOrigin=nil end
    restoreHook(c,v)
    if type(v.iceBranches)=="table" then
        for i=1,2 do
            local row=v.iceBranches[i]
            if type(row)~="table" then break end
            local b=newTributary(c.site,i)
            for _,field in ipairs(iceFields) do
                local limit=(field=="outlet" and 12) or (fractions[field] and 1) or pendantCapacity
                if bounded(row[field],limit) then b[field]=row[field] end
            end
            b.iceDrop=row.iceDrop==true and b.drop>0 or nil
            b.solidDrop=b.iceDrop
            if b.iceDrop or b.drop==0 then b.tipOrigin=nil end
            restoreHook(b,row)
            c.iceBranches=c.iceBranches or {}
            c.iceBranches[i]=b
            local active=b.icicle+b.tipWater+b.outlet+b.drop+(b.tipSteam or 0)
            if active>0 then c.branchActive=true end
            if b.drop>0 then c.movingIcicles=true end
            if enabled then s.runoffActive=s.runoffActive+active; s.steam=max(s.steam,b.tipSteam or 0) end
        end
    end
    if type(v.packets)=="table" then
        for i=1,capacity do
            local b=v.packets[i]
            if type(b)=="table" and bounded(b.p,1) and bounded(b.water,4) and bounded(b.ice,4)
                and bounded(b.snow,4) and bounded(b.serial,2147483647) and bounded(b.shape,2147483647) then
                local packet=takePacket(c)
                for _,k in ipairs(parcelFields) do packet[k]=b[k] end
                if not bounded(packet.steam,1) then packet.steam=nil end
                if not bounded(packet.sediment,1) or packet.water+packet.ice==0 then packet.sediment=nil end
                if enabled then s.steam=max(s.steam,packet.steam or 0) end
                c.packets[#c.packets+1]=packet
            end
        end
    end
end
function A.restoreRunoff(s,data)
    local net=allocate(s,data)
    s.runoffActive=0
    s.steam=s.siteSteam or 0
    s.drift=0
    for _,key in ipairs(A.edgeKeys) do
        local pair=type(data)=="table" and data[key]
        for id,c in ipairs(net[key] or empty) do
            local v=type(pair)=="table" and pair[id]
            if type(v)=="table" then
                restoreCorner(s,c,v,enabled[key])
            else
                -- Version 0.4 stored only global sites. Carry their real
                -- residue onto the matching bank without inventing motion.
                local snow,wet=s.sites.snow[id],s.sites.wet[id]
                c.bank,c.pool=snow.mass*.48,wet.mass*.48
                c.glaze=(wet.ice or 0)*.48
                if snow.mass>0 then c.bankSeed=snow.shape end
                if c.pool+c.glaze>0 then c.poolSeed=wet.shape end
            end
            if enabled[key] then
                local lingering=max(c.headSteam or 0,c.footSteam or 0,c.tipSteam or 0)
                s.steam=max(s.steam,lingering)
                s.drift=max(s.drift,c.drift)
                s.runoffActive=s.runoffActive+c.bank+c.loose+c.feed+c.footSnow+c.pool+c.glaze+c.headIce+c.spill+c.outlet+c.icicle+c.tipWater+c.drop+#c.packets+lingering+c.poolSediment+(c.pendingShape and 1 or 0)
            end
        end
    end
    if type(data)=="table" and type(data.retired)=="table" then
        for _,saved in ipairs(data.retired) do
            if type(saved)=="table" and bounded(saved.tripSeconds,3600) and saved.tripSeconds>0 then
                local c=newCorner(s.seed,"target",saved.side==-1 and 1 or 2)
                restoreCorner(s,c,saved,false)
                if c.pendingShape or #c.packets>0 or c.slipMass>0 then
                    c.tripSeconds=saved.tripSeconds
                    s.retiredCorners=s.retiredCorners or {}
                    s.retiredCorners[#s.retiredCorners+1]=c
                end
            end
        end
    end
end
