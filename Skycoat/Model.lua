local _, A = ...
local exp, max, min = math.exp, math.max, math.min
A.moduleKeys={"minimap","tracker","player","target","actionbar","xp","next","nextbar"}
A.moduleSalts={minimap=593,tracker=943,player=1493,target=2251,actionbar=3491,next=4253,nextbar=4937,xp=5741}
A.optionalModules={next=true,nextbar=true}
-- One settings switch controls the eight numbered bars. Each renderer keeps
-- its own attachment, brush deposits and runoff state across layout changes.
A.edgeKeys={unpack(A.moduleKeys)}
A.edgeSettings={}
A.actionBarNames={actionbar="MainActionBar"}
A.lazyRunoff={next=true,nextbar=true,xp=true}
function A.moduleSettingKey(key) return A.edgeSettings[key] or key end
for i,name in ipairs({"MultiBarBottomLeft","MultiBarBottomRight","MultiBarRight","MultiBarLeft","MultiBar5","MultiBar6","MultiBar7"}) do
    local key="actionbar"..(i+1)
    A.edgeKeys[#A.edgeKeys+1]=key
    A.actionBarNames[key]=name
    A.edgeSettings[key]="actionbar"
    A.lazyRunoff[key]=true
    A.moduleSalts[key]=6203+307*i
end
A.actionCaps={actioncapleft="LeftEndCap",actioncapright="RightEndCap"}
for i,key in ipairs({"actioncapleft","actioncapright"}) do
    A.edgeKeys[#A.edgeKeys+1]=key
    A.edgeSettings[key]="actionbar"
    A.lazyRunoff[key]=true
    A.moduleSalts[key]=8849+331*i
end
-- Chat windows are palette-only targets. They share one switch and never
-- allocate the contour model, runoff or brush state associated with edgeKeys.
A.moduleKeys[#A.moduleKeys+1]="chat"
A.chatWindowKeys={"chat"}
for index=2,10 do
    local key="chat"..index
    A.chatWindowKeys[index]=key
    A.edgeSettings[key]="chat"
end
local modulus = 2147483647
-- A private Park–Miller sequence. Products stay exact in Lua 5.1 doubles.
function A.hash(seed, salt)
    local n = ((seed + salt*69621) % (modulus-1))+1
    n=(n*48271)%modulus
    return (n*48271)%modulus
end
function A.unit(seed, salt) return A.hash(seed,salt)/modulus end

local materials = { "snow", "frost", "dust", "wet" }
local strength = { .32, .62, 1 }
local blowRate,sandPeriod=1.12,4096
local function approach(value, target, rate, dt)
    if value==target then return target end
    local v=target+(value-target)*exp(-rate*dt)
    if math.abs(target-v)<.00025 then return target end
    return v
end
A.approach=approach

function A.newState(seed)
    local s={seed=seed, episode=0, sites={}, kind=false, flow=0, melt=0, wind=0, windX=0, mist=0,
        rain=0, fall=0, blow=0, charge=0, dew=0, cold=0, snowPack=0, ice=0, glow=0, steam=0,
        condensation=0, sandImpact=0, sandGust=0, sandTravel=0, drift=0}
    for _,name in ipairs(materials) do
        s[name]=0
        local bank={}
        for i=1,A.slots do
            bank[i]={mass=0, shape=0}
            if name=="wet" then bank[i].ice=0; bank[i].zone="edges" end
        end
        s.sites[name]=bank
    end
    return s
end

local function episode(s,kind)
    if s.kind==kind then return end
    s.kind=kind
    s.episode=s.episode+1
    s.pattern=A.hash(s.seed,s.episode)
    s.windBearing=2*A.unit(s.pattern,603)-1
    for k,name in ipairs(materials) do
        for i,site in ipairs(s.sites[name]) do
            local key=A.hash(s.pattern,k*100+i)
            site.nextShape=key
            site.weight=.64+.36*A.unit(key,13)
            -- One dependable sheltered site, the rest arrive in an episode-specific order.
            local spread=name=="snow" and .48 or .80
            site.threshold=i==1 and 0 or .06+spread*A.unit(key,31)
            site.delay=2.3*A.unit(key,55)
        end
    end
    s.age=0
end

-- Once a site is brushed, each touched frame receives the same physical
-- inputs as the shared site. Its smaller local mass leaves room to collect
-- new material even while the unbrushed site is already at equilibrium.
local function updateCells(cells,operation,...)
    for id,mass in pairs(cells) do cells[id]=operation(mass,...) end
end
local function growMass(mass,target,speed,dt,sticking)
    if not target or mass>=target then return mass,0 end
    local grown=approach(mass,target,speed,dt)
    local melted=sticking and (grown-mass)*(1-sticking) or 0
    return grown-melted,melted
end
local function grow(site, incoming, age, dt, rate, cells, sticking)
    if incoming<=site.threshold or age<site.delay then return 0 end
    local glaze=site.ice or 0
    if site.mass==0 and glaze==0 then site.shape=site.nextShape end
    local load=site.weight*(.45+.55*incoming)
    local target=load-glaze
    local speed=rate*incoming
    local melted
    site.mass,melted=growMass(site.mass,target,speed,dt,sticking)
    if cells then updateCells(cells,growMass,target,speed,dt,sticking) end
    return melted,load
end

-- Once a powder patch is loaded, continued snowfall loosens it. Drain the
-- old footprint over several seconds before choosing the next landing spot.
local function prepareShedding(cap)
    if cap.shedShape~=cap.shape then
        cap.shedShape=cap.shape
        cap.shedAfter=18+34*A.unit(cap.shape,538)
        cap.shedDuration=2.4+1.8*A.unit(cap.shape,171)
        cap.shedDirection=A.unit(cap.shape,852)<.5 and -8 or 8
    end
end
function A.snowSlide(cap)
    if not cap.shedRemaining then return 0 end
    prepareShedding(cap)
    local phase=1-cap.shedRemaining/cap.shedDuration
    return cap.shedDirection*phase^2
end
local function slideSnow(cap,dt)
    local remaining=max(0,cap.shedRemaining-dt)
    local retained=remaining/cap.shedRemaining
    cap.mass=cap.mass*retained
    cap.shedRemaining=remaining>0 and remaining or nil
    if remaining==0 then cap.nextShape=A.hash(cap.shape,437) end
    return retained
end
local function settleSnow(cap,snow,age,dt,sticking,materialOnly)
    if cap.shedRemaining then return 0,nil,materialOnly and 1 or slideSnow(cap,dt) end
    local melt,load=grow(cap,snow,age,dt,.16,nil,sticking)
    if load and cap.mass>=.65*load then
        cap.loadedFor=(cap.loadedFor or 0)+dt
        prepareShedding(cap)
        if cap.loadedFor>=cap.shedAfter then
            cap.shedRemaining=cap.shedDuration
            cap.loadedFor=nil
        end
    else cap.loadedFor=nil end
    return melt,load,1
end

-- Mature hoarfrost fractures at a time chosen by its own shape. The bare
-- metal can nucleate a new crystal while the old fragments are still falling.
local frostFlight=1.1
local function growRime(s,site,frost,exposed,freezing,dt)
    if site.regrowIn then
        if dt<site.regrowIn then site.regrowIn=site.regrowIn-dt; return end
        dt=dt-site.regrowIn
        site.regrowIn=nil
    end
    local _,load=grow(site,frost*exposed,s.age,dt,.078)
    if freezing<=0 or site.mass<.12 then site.fractureIn=nil; return end
    if not site.fractureIn then
        -- An icy film leaves a smaller patch of bare metal for the roots.
        if not load or site.mass<.62*load*exposed then return end
        site.fractureIn=12+40*A.unit(site.shape,167)
    end
    site.fractureIn=site.fractureIn-dt
    if site.fractureIn>0 then return end
    if not site.shardAge then
        site.shardShape,site.shardMass,site.shardAge=site.shape,site.mass,0
        s.frostShards=(s.frostShards or 0)+1
    end
    site.mass,site.fractureIn=0,nil
    site.regrowIn=2+5*A.unit(site.shape,491)
    site.nextShape=A.hash(site.shape,769)
end

local function moveFrostShards(s,dt)
    if not s.frostShards then return end
    for _,site in ipairs(s.sites.frost) do
        if site.shardAge then
            site.shardAge=site.shardAge+dt
            if site.shardAge>=frostFlight then
                site.shardAge,site.shardShape,site.shardMass=nil,nil,nil
                s.frostShards=s.frostShards-1
            end
        end
    end
    if s.frostShards==0 then s.frostShards=nil end
end
A.frostFlight=frostFlight

local function remainder(mass,multiplier)
    if multiplier==1 then return mass end
    local left=mass*multiplier
    return left<.001 and 0 or left
end

local function decay(site, multiplier, cells)
    local before=site.mass
    site.mass=remainder(before,multiplier)
    if cells then updateCells(cells,remainder,multiplier) end
    return before-site.mass
end
local function addLiquid(mass,amount,capacity)
    return min(capacity,mass+amount)
end
local function changeWaterPhase(mass,ice,keepLiquid,keepGlaze,vaporShare)
    local retained=remainder(mass,keepLiquid)
    local frozen=mass-retained
    local glaze=remainder(ice,keepGlaze)
    local melted=ice-glaze
    local vapor=melted*vaporShare
    melted=melted-vapor
    return retained+melted,glaze+frozen,melted,vapor
end
local function condenseFilm(mass,target,drying,dt)
    return approach(mass,target,target>mass and .16 or drying,dt)
end

-- Both the thin films and the larger runoff pools change phase at 0 °C.
-- Evaporation rises more sharply with heat than contact melting does.
function A.surfaceFactors(celsius,memory,weatherFreeze,weatherWarmth)
    local drive=celsius/(5+math.abs(celsius))
    local above=max(0,celsius)
    local heat=above/20
    local sticking=exp(-above*above/36)
    if memory then
        -- Blend the signed phase rate so one patch cannot freeze and thaw
        -- simultaneously while its last temperature loses influence.
        local blended=drive*memory+(weatherWarmth-weatherFreeze)*(1-memory)
        local remaining=drive>0 and min(memory,max(0,blended)/drive) or 0
        heat=heat*remaining
        sticking=1-(1-sticking)*remaining
        drive=blended
    end
    return max(0,-drive),max(0,drive),heat,heat*(.4+.6*heat),sticking
end

local function updateSurfaceTemperature(s,air,kind,sun,dt)
    if type(air)=="number" and math.abs(air)<math.huge then
        -- The surface takes time to reach the new air temperature. A legacy
        -- cold cue can carry residual chill into the first modeled zone.
        local retain=exp(-.21*dt)
        local previous=s.surfaceC or -12*s.cold
        s.surfaceC=previous*retain+air*(1-retain)
        s.climateMemory=nil
        return true
    end
    local coldAir=air=="cold" or (air~="mild" and (kind=="snow" or kind=="frost"))
    s.cold=approach(s.cold,coldAir and 1 or 0,coldAir and .21 or .18+.13*sun,dt)
    if air=="unlocated" and s.surfaceC then
        -- A loading screen removes the air input. Stored heat relaxes
        -- toward the weather-only cue while the map is unavailable.
        local retain=exp(-dt/15)
        s.climateMemory=(s.climateMemory or 1)*retain
        s.surfaceC=s.surfaceC*retain-12*s.cold*(1-retain)
        if s.climateMemory<.001 then s.surfaceC,s.climateMemory=nil,nil end
    else
        s.surfaceC,s.climateMemory=nil,nil
    end
    return false,coldAir
end

local function surfaceGlow(celsius)
    return celsius and A.smooth((celsius-32)/12) or 0
end

function A.forgeVapor(celsius)
    local visible=celsius and A.smooth((celsius-23)/10) or 0
    return visible,.55*visible
end

-- A small volume of vapor lingers above the source. Its optical strength
-- follows the rate of mass actually lost during this step.
function A.steamLevel(previous,escaped,dt)
    if escaped<=0 and not previous then return end
    local target=1-exp(-24*escaped/dt)
    if target<.001 then target=0 end
    local level=approach(previous or 0,target,2.5,dt)
    if level>0 then return level end
end

local function siteSteam(site,escaped,dt,shape,zone)
    if escaped>0 then
        if site.steamShape~=shape or site.steamZone~=zone then site.steam=nil end
        site.steamShape,site.steamZone=shape,zone
    end
    site.steam=A.steamLevel(site.steam,escaped,dt)
    if not site.steam then site.steamShape,site.steamZone=nil,nil end
    return site.steam or 0
end

local function profileFraction(ambient,key)
    local v=type(ambient)=="table" and ambient[key]
    return type(v)=="number" and v>=0 and v<=1 and v or 0
end

local function humidEdge(s,air,modeled,ambient)
    local humidity=profileFraction(ambient,"humidity")
    if humidity<=.68 or air=="cold" or air=="unlocated" then return 0,0 end
    -- An explicit humidity probe without Celsius uses a temperate reference.
    -- Sheltered thin edges can be cooler than the bulk frame by four degrees.
    local airC=modeled and air or 20
    local metal=s.surfaceC or (18-23*s.cold)
    local dewPoint=airC-20*(1-humidity)
    local excess=dewPoint-(metal-4)
    local moist=A.smooth((humidity-.68)/.22)*A.smooth((airC-10)/10)
    local film=moist*A.smooth(excess/3.5)*A.smooth((metal+2)/6)
    local saturated=moist*A.smooth((excess+.4)/1.4)
    return film,saturated
end

-- The read loop supplies realm minutes and weather once for every material.
-- Reuse this small input snapshot across fixed simulation steps and previews.
local targets={}
local function weatherTargets(minute,day,kind,level,gain)
    if targets.minute~=minute or targets.day~=day then
        targets.minute,targets.day=minute,day
        targets.dawn,targets.sun=nil,nil
    end
    if not targets.sun then
        local dawn,noon,dusk=A.light(minute,day)
        targets.dawn,targets.sun=dawn,.33*dawn+noon+.17*dusk
    end
    if targets.kind~=kind or targets.level~=level or targets.gain~=gain then
        local power=(strength[level] or 0)*(gain or 1)
        targets.kind,targets.level,targets.gain=kind,level,gain
        targets.power=power
        targets.rain=(kind=="rain" or kind=="storm") and power or 0
        targets.snow=kind=="snow" and power or 0
        targets.sand=kind=="sand" and min(1,max(0,power)) or 0
        targets.storm=kind=="storm" and power or 0
        targets.wind=max(.55*targets.rain,.60*targets.snow,.95*targets.sand,targets.storm,kind=="wind" and power or 0)
        targets.mist=max(.13*targets.rain,.16*targets.snow,.65*targets.sand,.23*targets.storm,kind=="fog" and power or 0)
    end
    return targets
end

local function bareSites(s)
    for i=1,A.slots do
        local cap,rime,grit,film=s.sites.snow[i],s.sites.frost[i],s.sites.dust[i],s.sites.wet[i]
        if cap.mass~=0 or rime.mass~=0 or grit.mass~=0 or film.mass~=0 or film.ice~=0
            or cap.shedRemaining or cap.loadedFor or rime.regrowIn or film.zone~="edges"
            or cap.steam or rime.steam or film.steam then return false end
    end
    return true
end

-- Between material ticks the renderer uses the latest wind and airborne load.
local function flightAir(s)
    return {wind=s.wind,windX=s.windX,windBearing=s.windBearing,fall=s.fall,
        blow=s.blow,sandImpact=s.sandImpact,rain=s.rain,melt=s.melt}
end
function A.freezeFlightAir(s)
    if s and not s.frozenAir then s.frozenAir=flightAir(s) end
end
function A.advanceAirMotion(s,dt,airborne)
    if dt>0 then s.frozenAir=nil end
    s.flow=(s.flow+dt*(.24+.78*s.wind))%10000
    local travel=airborne or dt*s.blow
    if travel>0 then s.sandTravel=(s.sandTravel+.33*travel)%sandPeriod end
end

function A.advanceMotion(s,dt)
    if dt<=0 then return end
    A.advanceAirMotion(s,dt)
    moveFrostShards(s,dt)
    if s.snow>0 then
        local phases=s.brush and s.brush.phases
        for i,cap in ipairs(s.sites.snow) do
            if cap.shedRemaining then
                local previous=cap.mass
                local retained=slideSnow(cap,dt)
                s.snow=max(0,s.snow+(cap.mass-previous)/A.slots)
                if phases and phases[i] then
                    for _,cell in pairs(phases[i]) do cell.snow=cell.snow*retained end
                end
            end
        end
    end
    if s.runoff then A.advanceRunoffMotion(s,dt) end
end

-- The model belongs to the world, not a frame. A hidden/reopened surface samples
-- these very same sites. Geometry is derived from each site's latched shape.
function A.advance(s, minute, kind, level, gain, dt, nativeDay, thermalOverride, ambient, materialOnly)
    if s.loopRefill~=nil then
        if s.loopRefill then A.leaveBrushLoop(s.loopRefill) end
        s.loopRefill=nil
    end
    episode(s,kind)
    if dt<=0 then return end
    s.age=s.age+dt
    local inputs=weatherTargets(minute,nativeDay,kind,level,gain)
    local power,rain,snow,sand,storm=inputs.power,inputs.rain,inputs.snow,inputs.sand,inputs.storm
    local sun,dawn=inputs.sun,inputs.dawn
    local modeled,coldAir=updateSurfaceTemperature(s,thermalOverride,kind,sun,dt)
    s.glow=surfaceGlow(s.surfaceC)
    local visible,vaporShare=A.forgeVapor(s.surfaceC)
    local freezing=max(0,(s.cold-.42)/.58)
    local warmth=max(0,1-s.cold/.42)
    local heat,dryingHeat,sticking=0,0,1
    if s.surfaceC then
        freezing,warmth,heat,dryingHeat,sticking=A.surfaceFactors(s.surfaceC,s.climateMemory,freezing,warmth)
        coldAir=freezing>0
        if modeled then s.cold=freezing end
    end
    -- Integrate the age of an existing frozen cover in simulation seconds.
    -- Rain alone, dry cold and a paused simulation cannot age a fresh bank.
    if s.snow>.035 and freezing>0 then
        s.snowPack=min(1,s.snowPack+dt*freezing/60)
    elseif s.snow<=.001 then
        s.snowPack=0
    elseif warmth>0 then
        s.snowPack=max(0,s.snowPack-dt*warmth/18)
    end
    local filmTarget,shield=humidEdge(s,thermalOverride,modeled,ambient)
    local filmDrying=.055+.055*heat
    s.condensation=condenseFilm(s.condensation,filmTarget,filmDrying,dt)
    local brush=s.brush
    if brush and brush.condensation then
        for _,cells in pairs(brush.condensation) do updateCells(cells,condenseFilm,filmTarget,filmDrying,dt) end
    end
    local condense=filmTarget*s.condensation
    s.condenseRate=condense>0 and condense or nil
    s.humidShield=shield>0 and shield or nil
    local ground=profileFraction(ambient,"sand")
    s.groundSand=ground>0 and ground or nil
    visible,vaporShare=visible*(1-shield),vaporShare*(1-shield)
    local dew=(kind=="dew" and power or (kind=="clear" and dawn*.40 or 0))*(coldAir and 0 or warmth)
    if s.surfaceC and kind=="clear" and dew>0 then dew=dew*exp(-heat*heat)*(1-visible) end
    -- Vapour can nucleate rime on a dry edge. Rain favours a liquid film or glaze.
    local airRime=(modeled or thermalOverride=="cold") and .84 or 0
    local rimeSource=max(airRime,kind=="frost" and power or snow*(1-.18*sun))
    local frost=coldAir and rimeSource*freezing*(1-.85*rain) or 0
    local wind,mist=inputs.wind,inputs.mist
    if rain>0 and s.rain==0 then s.rainSeed=s.pattern end
    if snow>0 and s.fall==0 then s.fallSeed=s.pattern end
    if sand>0 and s.blow==0 then s.blowSeed=s.pattern end
    if mist>0 and s.mist==0 then s.mistSeed=s.pattern end
    s.wind=approach(s.wind,wind,.74,dt)
    s.windX=approach(s.windX,wind*s.windBearing,.46,dt)
    s.mist=approach(s.mist,mist,.43,dt)
    s.rain=approach(s.rain,rain,1.30,dt)
    s.fall=approach(s.fall,snow,1.05,dt)
    local airborne=0
    if sand>0 or s.blow>0 then
        local before=s.blow
        s.blow=approach(before,sand,blowRate,dt)
        -- Integrate the airborne load over the step, including the tail as
        -- the wind subsides. Changing reports never restarts a grain's flight.
        if not materialOnly then airborne=max(0,sand*dt+(before-s.blow)/blowRate) end
    end
    local impact=0
    if sand>0 then
        local phase=2*math.pi*A.unit(s.pattern,347)+1.55*s.age+.62*math.sin(.63*s.age)
        impact=sand*(.79+.21*math.sin(phase))
    end
    s.sandImpact=approach(s.sandImpact,min(1,impact),2.6,dt)
    s.sandGust=s.sandImpact
    s.dew=approach(s.dew,dew,.20,dt)
    s.charge=approach(s.charge,storm,.61,dt)
    if not materialOnly then
        A.advanceAirMotion(s,dt,airborne)
        moveFrostShards(s,dt)
    end

    local wetIncoming=max(rain,.82*dew,.68*condense)
    if snow==0 and frost==0 and sand==0 and wetIncoming==0 and not brush and bareSites(s) then
        -- Corners can still carry a bead or a pile after all surface deposits have dried.
        s.snow,s.frost,s.dust,s.wet,s.ice,s.siteSteam,s.steam=0,0,0,0,0,nil,0
        s.melt=approach(s.melt,0,.75,dt)
        if A.advanceRunoff then A.advanceRunoff(s,dt,sun,visible,vaporShare,0,materialOnly) end
        return
    end
    local weatherShare=1-(modeled and 1 or s.climateMemory or 0)
    local insulation=1-.98*snow*weatherShare
    local snowWarmth=max(warmth,coldAir and 0 or .45*sun*weatherShare)
    local thaw=exp(-dt*(.004+.103*sun+.037*rain)*insulation*snowWarmth-dt*.070*heat)
    local defrost=exp(-dt*(.006+.087*sun+.041*rain)*warmth-dt*.075*heat)
    local scour=exp(-dt*(.004+.22*rain+.025*snow))
    local rainShield=1-.94*rain
    local dry=exp((-dt*(.015+.054*sun+.012*s.wind)*rainShield*warmth-dt*.046*dryingHeat*rainShield)*(1-.93*shield))
    local keepLiquid=exp(-dt*.29*freezing)
    local keepGlaze=exp(-dt*(.075+.16*sun+.08*rain)*warmth-dt*.13*heat)
    local peakSteam=0
    local snowSum,frostSum,dustSum,wetSum,iceSum,melted=0,0,0,0,0,0
    for i=1,A.slots do
        local rime=s.sites.frost[i]
        local cap=s.sites.snow[i]
        local grit=s.sites.dust[i]
        local water=s.sites.wet[i]
        local dustCells=brush and brush.dust and brush.dust[i]
        local phases=brush and brush.phases and brush.phases[i]
        local snowMelt=cap.mass>0 and decay(cap,thaw) or 0
        local snowShape=cap.shape
        -- New flakes land at their snow site. The portion that cannot stick
        -- to warm metal feeds that site's film immediately.
        local contactMelt,snowTarget,snowRetained=0,nil,1
        if snow>0 or cap.loadedFor or cap.shedRemaining then
            contactMelt,snowTarget,snowRetained=settleSnow(cap,snow,s.age,dt,sticking,materialOnly)
        end
        if contactMelt>snowMelt then snowShape=cap.shape end
        snowMelt=snowMelt+contactMelt
        local snowVapor=snowMelt*vaporShare
        snowMelt=snowMelt-snowVapor
        local frostLoss=rime.mass>0 and decay(rime,defrost) or 0
        local frostVapor=frostLoss*vaporShare
        local frostMelt=.68*(frostLoss-frostVapor)
        local melt=snowMelt+frostMelt
        if grit.mass>0 or dustCells then decay(grit,scour,dustCells) end
        local filmShape,filmZone=water.shape,water.zone
        local filmVapor=water.mass>0 and decay(water,dry)*visible or 0
        if water.mass==0 and water.ice==0 then
            water.zone="edges"
            if melt>0 then
                local fromSnow=snowMelt>=frostMelt
                water.shape=fromSnow and snowShape or rime.shape
                water.zone=fromSnow and "top" or "edges"
            end
        end
        water.mass=addLiquid(water.mass,melt*.94,1-water.ice)
        if frost>0 or rime.fractureIn or rime.regrowIn then
            growRime(s,rime,frost,max(0,1-water.mass-water.ice),freezing,dt)
        end
        if sand>0 then grow(grit,sand,s.age,dt,.12,dustCells) end
        local wetTarget
        if wetIncoming>0 then
            local _,load=grow(water,wetIncoming,s.age,dt,.28)
            wetTarget=load
        end
        -- Both phases occupy one deposit. Moving mass keeps its original footprint.
        local glazeMelt,glazeVapor=0,0
        if water.mass>0 or water.ice>0 then
            water.mass,water.ice,glazeMelt,glazeVapor=changeWaterPhase(water.mass,water.ice,keepLiquid,keepGlaze,vaporShare)
        end
        -- A brushed site's snow, film and bonded ice travel through the
        -- same phase changes together. Only snow still here can feed this film.
        if phases then
            for _,cell in pairs(phases) do
                local left=remainder(cell.snow,thaw)
                local oldMelt=cell.snow-left
                local contact
                cell.snow,contact=growMass(left,snowTarget,.16*snow,dt,sticking)
                cell.snow=cell.snow*snowRetained
                local melt=oldMelt+contact
                melt=melt-melt*vaporShare+frostMelt
                local film=addLiquid(remainder(cell.wet,dry),melt*.94,1-cell.glaze)
                film=growMass(film,wetTarget and wetTarget-cell.glaze,.28*wetIncoming,dt)
                cell.wet,cell.glaze=changeWaterPhase(film,cell.glaze,keepLiquid,keepGlaze,vaporShare)
            end
        end
        if visible>0 or s.steam>0 then
            peakSteam=max(peakSteam,siteSteam(cap,snowVapor,dt,snowShape,"top"),
                siteSteam(rime,frostVapor,dt,rime.shape,"edges"),
                siteSteam(water,filmVapor+glazeVapor,dt,filmShape,filmZone))
        end
        snowSum=snowSum+cap.mass
        frostSum=frostSum+rime.mass
        dustSum=dustSum+grit.mass
        wetSum=wetSum+water.mass
        iceSum=iceSum+water.ice
        melted=melted+melt+glazeMelt
    end
    s.snow,s.frost,s.dust,s.wet=snowSum/A.slots,frostSum/A.slots,dustSum/A.slots,wetSum/A.slots
    s.ice=iceSum/A.slots
    s.melt=approach(s.melt,min(1,16*melted/(dt*A.slots)),.75,dt)
    s.siteSteam=peakSteam>0 and peakSteam or nil
    s.steam=peakSteam
    if brush then A.cleanBrushedSites(s) end
    if A.advanceRunoff then
        local moisture=max(snow,profileFraction(ambient,"humidity"),kind=="frost" and power or 0)
        A.advanceRunoff(s,dt,sun,visible,vaporShare,frost*moisture,materialOnly)
    end
end

-- The capture has a saturated, repeatable rain film. Deposit positions come
-- from the same material model. Analytic periodic inputs close every layer,
-- including the lag of the wet sheen and the phase of each animated bead.
function A.primeLoop(seed)
    local s=A.newState(seed)
    for i=1,130 do A.advance(s,1170,"rain",2,1,.5) end
    s.loopRefill=false
    return s
end

function A.loopPhase(t)
    local offset=t%A.period.loop
    -- Frames summed from an arbitrary client-time origin can end a fraction
    -- of a microsecond to either side of the same analytic loop boundary.
    if offset<.000001 or A.period.loop-offset<.000001 then return 0 end
    return offset/A.period.loop
end
function A.sampleLoop(s,t,dt,motionTime)
    motionTime=motionTime or t
    local materialPhase=A.loopPhase(t)
    local minute,kind,level,rain=A.loopScene(materialPhase*A.period.loop)
    local phase=2*math.pi*materialPhase
    s.rain=.62*rain
    s.wind=.06+.32*rain
    s.windX=s.wind*s.windBearing
    s.mist=.018+.075*rain
    s.flow=A.loopPhase(motionTime)
    s.film=.89+.11*math.cos(phase-.9)
    if s.loopRefill then A.refillBrushLoop(s,t,dt,s.loopMotionSampledAt or motionTime-(dt or 0),motionTime) end
    s.loopMotionSampledAt=motionTime
    return minute,kind,level
end

local savedNumbers={"age","wind","windX","mist","rain","fall","blow","melt","dew","charge","flow","cold","surfaceC","climateMemory",
    "rainSeed","fallSeed","blowSeed","mistSeed"}
local ambientFractions={"snowPack","condensation","condenseRate","humidShield","groundSand","sandImpact"}
function A.saveState(s)
    local data={seed=s.seed,episode=s.episode,kind=s.kind,sandTravel=s.sandTravel,sites={}}
    if s.frozenAir then data.frozenAir=flightAir(s.frozenAir) end
    for _,key in ipairs(savedNumbers) do data[key]=s[key] end
    for _,key in ipairs(ambientFractions) do data[key]=s[key] end
    for _,name in ipairs(materials) do
        local bank={}
        for i,site in ipairs(s.sites[name]) do
            local entry={site.mass,site.shape,site.zone,site.ice,site.steam,site.steamShape,site.steamZone}
            if name=="snow" then
                entry.loadedFor,entry.shedRemaining,entry.nextShape=site.loadedFor,site.shedRemaining,site.nextShape
            elseif name=="frost" then
                entry.fractureIn,entry.regrowIn,entry.nextShape=site.fractureIn,site.regrowIn,site.nextShape
                entry.shardShape,entry.shardMass,entry.shardAge=site.shardShape,site.shardMass,site.shardAge
            end
            bank[i]=entry
        end
        data.sites[name]=bank
    end
    if s.brush then data.brush=A.copyBrushedSites(s,s.brush) end
    if A.saveRunoff then data.runoff=A.saveRunoff(s) end
    return data
end

function A.restoreState(data,seed)
    if type(data)~="table" or not A.finite(data.seed) or not A.weatherNames[data.kind]
        or not A.finite(data.episode) or data.episode<1 or type(data.sites)~="table" then return A.newState(seed) end
    local s=A.newState(data.seed)
    s.episode=data.episode-1
    episode(s,data.kind)
    local air=data.frozenAir
    if type(air)=="table" then
        local valid=true
        for _,k in ipairs({"wind","windX","windBearing","fall","blow","sandImpact","rain","melt"}) do
            local v=air[k]
            local lo=(k=="windX" or k=="windBearing") and -1 or 0
            if not (k=="windBearing" and v==nil) and (not A.finite(v) or v<lo or v>1) then valid=false; break end
        end
        if valid then s.frozenAir=flightAir(air) end
    end
    for _,key in ipairs(savedNumbers) do
        if A.finite(data[key]) then s[key]=data[key] end
    end
    for _,key in ipairs(ambientFractions) do
        local v=data[key]
        if A.finite(v) and v>=0 and v<=1 then s[key]=v end
    end
    if A.finite(data.sandTravel) and data.sandTravel>=0 and data.sandTravel<sandPeriod then
        s.sandTravel=data.sandTravel
    end
    s.sandGust=s.sandImpact
    s.blow=min(1,max(0,s.blow))
    s.cold=min(1,max(0,s.cold))
    s.glow=surfaceGlow(s.surfaceC)
    if s.climateMemory then s.climateMemory=min(1,max(0,s.climateMemory)) end
    local iceSum=0
    for _,name in ipairs(materials) do
        local bank,sum=data.sites[name],0
        if type(bank)~="table" then return A.newState(seed) end
        for i,site in ipairs(s.sites[name]) do
            local old=bank[i]
            if type(old)~="table" or not A.finite(old[1]) or not A.finite(old[2]) then return A.newState(seed) end
            site.mass=min(1,max(0,old[1])); site.shape=old[2]; sum=sum+site.mass
            if name=="snow" then
                if A.finite(old.shedRemaining) and old.shedRemaining>0 and old.shedRemaining<=4.2 then
                    site.shedRemaining=old.shedRemaining
                elseif A.finite(old.loadedFor) and old.loadedFor>=0 and old.loadedFor<=52 then
                    site.loadedFor=old.loadedFor
                end
            elseif name=="frost" then
                if site.mass>0 and A.finite(old.fractureIn) and old.fractureIn>0 and old.fractureIn<=52 then
                    site.fractureIn=old.fractureIn
                elseif site.mass==0 and A.finite(old.regrowIn) and old.regrowIn>0 and old.regrowIn<=7 then
                    site.regrowIn=old.regrowIn
                end
                if A.finite(old.shardAge) and old.shardAge>=0 and old.shardAge<frostFlight
                    and A.finite(old.shardMass) and old.shardMass>0 and old.shardMass<=1
                    and A.finite(old.shardShape) and old.shardShape>=0 and old.shardShape<modulus then
                    site.shardShape,site.shardMass,site.shardAge=math.floor(old.shardShape),old.shardMass,old.shardAge
                    s.frostShards=(s.frostShards or 0)+1
                end
            end
            if (name=="snow" or name=="frost") and A.finite(old.nextShape) and old.nextShape>0 and old.nextShape<modulus then
                site.nextShape=math.floor(old.nextShape)
            end
            if name~="dust" and A.finite(old[5]) and old[5]>0 and old[5]<=1 and A.finite(old[6])
                and (old[7]=="top" or old[7]=="edges") then
                site.steam,site.steamShape,site.steamZone=old[5],old[6],old[7]
                s.steam=max(s.steam,site.steam)
            end
            if name=="wet" then
                site.zone=old[3]=="top" and "top" or "edges"
                if A.finite(old[4]) then site.ice=min(1-site.mass,max(0,old[4])) end
                iceSum=iceSum+site.ice
            end
        end
        s[name]=sum/A.slots
    end
    s.ice=iceSum/A.slots
    s.siteSteam=s.steam>0 and s.steam or nil
    if data.brush and A.copyBrushedSites then s.brush=A.copyBrushedSites(s,data.brush) end
    if A.restoreRunoff then A.restoreRunoff(s,data.runoff) end
    return s
end
