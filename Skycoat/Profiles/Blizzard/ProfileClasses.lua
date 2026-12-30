local _,A=...
local min,max=math.min,math.max
local byID={}
A.profileClasses={}

function A.registerProfileClass(def)
    assert(type(def)=="table" and type(def.id)=="string" and def.id:match("^[%a][%w_]*$")
        and not byID[def.id],"duplicate or invalid profile class id")
    assert(type(def.label)=="string" and def.label~="" and type(def.category)=="string"
        and def.category~="" and type(def.sample)=="function"
        and (def.advance==nil or type(def.advance)=="function")
        and (def.steady==nil or type(def.steady)=="function")
        and (def.pulse==nil or type(def.pulse)=="function")
        and (def.fade==nil or type(def.fade)=="boolean"),"invalid profile class definition")
    byID[def.id]=def
    A.profileClasses[#A.profileClasses+1]=def
    if A.addProfileClassOption then A.addProfileClassOption(def) end
    if A.profileClassChanged then A.profileClassChanged(def.id,A.profileClassEnabled(def.id)) end
end

-- Only public extensions pay for protected calls. Disable a faulty class for
-- the session, including its dependent particles, without saving a preference.
local failures={}
local readable,finite=A.readableProfileValue,A.finite
local function optionalNumber(n)
    return readable(n) and (n==nil or finite(n))
end
local function optionalFlag(v)
    return readable(v) and (v==nil or type(v)=="boolean")
end
local validators={
    sample=function(amount,thaw,serial,broken,mass,repair)
        return finite(amount) and optionalFlag(thaw) and optionalNumber(serial)
            and optionalFlag(broken) and optionalNumber(mass) and optionalNumber(repair)
    end,
    advance=optionalNumber,
    pulse=function(lit,phase,duration)
        return readable(lit) and type(lit)=="boolean" and finite(phase) and finite(duration) and duration>0
    end,
    steady=function(value) return readable(value) and type(value)=="boolean" end,
}
local function protect(id,stage,callback,valid,views)
    assert(type(callback)=="function","invalid external callback")
    return function(state,...)
        if not failures[id] then
            -- Extension scratch fields belong to this class and model only.
            -- Drop the parent reference before returning to Lua 5.1's GC.
            local meta=views[state]
            if not meta then
                meta={__metatable=false}
                meta.view=setmetatable({},meta)
                views[state]=meta
            end
            local previous=meta.__index
            meta.__index=state
            local ok,a,b,c,d,e,f=pcall(callback,meta.view,...)
            meta.__index=previous
            if ok and valid(a,b,c,d,e,f) then return a,b,c,d,e,f end
            local reason=ok and "invalid result" or readable(a) and type(a)=="string" and a:sub(1,180) or "callback failed"
            failures[id]=stage.." · "..reason
            A.profileClassChanged(id,false)
        end
        if stage=="pulse" then return false,0,1 end
        if stage=="steady" then return false end
        return 0,false
    end
end
function A.registerExternalClass(def)
    assert(type(def)=="table","invalid external class")
    local copy={}
    for key,value in pairs(def) do copy[key]=value end
    -- Only internal visual mixes can request a second shared sample.
    copy.companion=nil
    local views=setmetatable({},{__mode="k"})
    for stage,valid in pairs(validators) do
        if copy[stage]~=nil then copy[stage]=protect(copy.id,stage,copy[stage],valid,views) end
    end
    A.registerProfileClass(copy)
end
function A.classFailureStatus(say)
    for id,reason in pairs(failures) do say("Effect class "..id.." disabled · "..reason) end
end

function A.profileClassEnabled(id)
    if failures[id] then return false end
    local settings=SkycoatDB
    local saved=type(settings)=="table" and settings.profileClasses
    return type(saved)~="table" or saved[id]~=false
end

function A.setProfileClassEnabled(id,enabled)
    assert(byID[id] and type(enabled)=="boolean","invalid profile class setting")
    if failures[id] or A.profileClassEnabled(id)==enabled then return end
    if type(SkycoatDB)~="table" then SkycoatDB={} end
    if type(SkycoatDB.profileClasses)~="table" then SkycoatDB.profileClasses={} end
    SkycoatDB.profileClasses[id]=enabled
    if A.profileClassChanged then A.profileClassChanged(id,enabled) end
    if A.refreshOptions then A.refreshOptions() end
end

function A.profileClassDefinition(id)
    return byID[id]
end

-- Store only opt-outs, keyed by the stable surface ID (never the host frame,
-- its current provider or the shared module switch).
function A.surfaceEffectSettings(key)
    local all=type(SkycoatDB)=="table" and SkycoatDB.surfaceEffects
    local entry=type(all)=="table" and all[key]
    if type(entry)=="table" then return entry end
end

function A.localEffectEnabled(settings,id)
    if not settings then return true end
    local def=byID[id]
    return settings[id]~=false and not (def and def.particle and def.material and settings[def.material]==false)
end

function A.surfaceEffectAvailable(key,id)
    local def=byID[id]
    if not def or not A.profileClassEnabled(id) then return false end
    if (def.fragments or id=="snowlip" or id=="iceplate") and type(SkycoatDB)=="table"
        and SkycoatDB.fractures==false then return false end
    if def.particle and def.material then
        local settings=A.surfaceEffectSettings(key)
        return A.profileClassEnabled(def.material) and (not settings or settings[def.material]~=false)
    end
    return true
end

function A.surfaceEffectEnabled(key,id)
    local settings=A.surfaceEffectSettings(key)
    return (not settings or settings[id]~=false) and A.surfaceEffectAvailable(key,id)
end

local function changed(key)
    if A.surfaceEffectsChanged then A.surfaceEffectsChanged(key) end
    if A.refreshOptions then A.refreshOptions() end
end

function A.resetSurfaceEffects(key)
    local all=type(SkycoatDB)=="table" and SkycoatDB.surfaceEffects
    if type(all)~="table" or key and not all[key] then return end
    if key then all[key]=nil end
    if not key or not next(all) then SkycoatDB.surfaceEffects=nil end
    changed(key)
end

function A.setSurfaceEffectEnabled(key,id,enabled)
    assert(type(key)=="string" and key~="" and byID[id] and type(enabled)=="boolean","invalid surface effect setting")
    local settings=A.surfaceEffectSettings(key)
    if enabled then
        if not settings or settings[id]~=false then return end
        settings[id]=nil
        if not next(settings) then return A.resetSurfaceEffects(key) end
    else
        if settings and settings[id]==false then return end
        if type(SkycoatDB)~="table" then SkycoatDB={} end
        if type(SkycoatDB.surfaceEffects)~="table" then SkycoatDB.surfaceEffects={} end
        settings=settings or {}
        SkycoatDB.surfaceEffects[key]=settings
        settings[id]=false
    end
    changed(key)
end

-- Only the exposed deposit can shed loose particles. The first D02/D03
-- stage is a fading dust film, not yet deep enough to feed a side stream.
local function sandMass(s)
    return max(s.dust or 0,s.drift or 0)
end
function A.sandSlideReady(s,settings)
    return sandMass(s)>1/8 and (not settings or settings.sand~=false) and A.profileClassEnabled("sand")
        and (s.sandOnTop==true or (s.snow or 0)<=0 or settings and settings.snow==false or not A.profileClassEnabled("snow"))
end
function A.snowSlideReady(s,settings)
    return (s.snow or 0)>0 and (not settings or settings.snow~=false) and A.profileClassEnabled("snow")
        and (not s.sandOnTop or sandMass(s)<=0 or settings and settings.sand==false or not A.profileClassEnabled("sand"))
end

-- A particle class drives any number of precomputed emitter strips. The
-- weather signal is looked up once per class, independent of particle count.
function A.registerParticleClass(spec)
    assert(type(spec)=="table" and type(spec.signals)=="table","missing particle signals")
    local signals={}
    for kind,key in pairs(spec.signals) do
        assert(type(kind)=="string" and type(key)=="string" and key~="","invalid particle signal")
        signals[kind]=key
    end
    local source=byID[spec.material]
    local needsSnow=spec.material=="snow"
    assert(not spec.material or source and source.category=="material" and not source.particle,
        "particle material must be a registered deposit")
    local low,high=spec.start or 0,spec.full or 1
    assert(A.finite(low) and A.finite(high) and low>=0 and high<=1 and low<high,"invalid particle range")
    local inverse=1/(high-low)
    local runoff=spec.thaw==true
    assert(not runoff or source,"thaw requires a deposit")
    A.registerProfileClass({
        id=spec.id,label=spec.label,category="fast",fade=true,particle=true,
        material=spec.material,companion=needsSnow and "sand" or nil,fragments=spec.fragments==true,idleWhenDry=not signals.clear,
        sample=function(s,settings)
            local key=signals[s.kind]
            local signal=key and s[key]
            if not A.finite(signal) then signal=0 end
            if not source then return min(1,max(0,signal)),false end
            if signal<=0 and not (runoff and (s.melt or 0)>0) then return 0,false end
            if needsSnow and not A.snowSlideReady(s,settings) then return 0,false end
            local mass,thaw=source.sample(s)
            if not A.finite(mass) or mass<=low then return 0,false end
            if thaw then signal=runoff and A.finite(s.melt) and s.melt or 0 end
            return min(1,(mass-low)*inverse)*min(1,max(0,signal)),false
        end,
    })
end

-- One weather clock for all exposed edges. Only draw a new interval when
-- entering the cold or releasing a gust. A sleeping UI has no backlog.
local function coldAir(s)
    if s.kind=="indoors" then return false end
    local settings=SkycoatDB
    if settings and settings.reduced then return false end
    if s.surfaceC then return s.surfaceC<=0 end
    return (s.cold or 0)>.42
end
local function gustDelay(s,first)
    local n=A.hash(s.pattern or s.seed,911+(s.iceWindSerial or 0))
    local draw=A.unit(n,n%65536)
    if first then return 3+3*draw end
    return 10+11*draw
end
A.registerProfileClass({
    id="icewind",label="Light ice wind",category="fast",burst=true,
    advance=function(s,dt)
        if not coldAir(s) then s.iceWindWait=nil; return end
        if dt<=0 then return end
        if not s.iceWindWait or s.iceWindEpisode~=s.episode or dt>2.5 then
            s.iceWindEpisode,s.iceWindWait=s.episode,gustDelay(s,true)
            if dt>2.5 then return end
        end
        s.iceWindWait=s.iceWindWait-dt
        if s.iceWindWait<=0 then
            s.iceWindSerial=(s.iceWindSerial or 0)+1
            s.iceWindWait=gustDelay(s,false)+s.iceWindWait
        end
    end,
    sample=function(s)
        return coldAir(s) and 1 or 0,false,s.iceWindSerial or 0
    end,
})

local function channel(key)
    return function(s) return min(1,max(0,s[key] or 0)),false end
end
local function thawing(s)
    local _,warmth=A.profileWeatherPhase(s)
    return warmth>0
end
local function frozen(s,mass)
    -- Meltwater drains for a while after the surface freezes again.
    local thaw=mass>0 and (s.melt or 0)>0 and thawing(s)
    return min(1,max(0,mass)),thaw
end
local function add(id,label,category,sample,fade,companion)
    A.registerProfileClass({id=id,label=label,category=category,sample=sample,fade=fade,companion=companion})
end

-- The world model keeps precipitation, its remaining wet film and actual
-- meltwater separate. Only a frozen deposit can supply the latter.
-- As the gust builds, transfer most of the straight shower to W02. Rain
-- supply (including wetness and runoff) is unchanged by the visual mix.
local function shower(s,settings)
    local rain=s.rain or 0
    local gust=s.charge or 0
    if gust>0 and (not settings or settings.storm~=false) and A.profileClassEnabled("storm") then rain=rain*(1-.82*gust) end
    return rain,false
end
A.registerProfileClass({id="rain",label="Rain",category="fast",companion="storm",fade=true,sample=shower,
    steady=function(s,amount,_,_,_,_,settings) return amount==shower(s,settings) end})
-- Only rain can feed these drops. A thin wet rim persists after runoff
-- stops. Thaw has its own water budget and must not spawn a second stream.
A.registerProfileClass({
    id="runoff",label="Rain droplets",category="fast",fade=true,
    sample=function(s)
        return min(1,max(0,((s.wet or 0)-.12)/.65)),false
    end,
    steady=function(s,amount)
        local wet=s.wet or 0
        return amount==0 and wet<=.12 or amount==1 and wet>=.77
    end,
})
A.registerProfileClass({
    id="rainfilm",label="Water film",category="material",
    steady=function(s,amount,drying)
        if amount~=max(s.wet or 0,s.thawFilm or 0) then return false end
        return amount==0 or drying==((s.rain or 0)<.01 and (s.melt or 0)<.04)
    end,
    sample=function(s)
        local amount=max(s.wet or 0,s.thawFilm or 0)
        return min(1,amount),amount>0 and (s.rain or 0)<.01 and (s.melt or 0)<.04
    end,
})
-- One gust per deposit. A static cold bank cannot regenerate a missing
-- lip just because the weather changed or a native animation completed.
local function advanceSnowLip(s)
    local mass,stage=s.snow or 0,s.snowlipStage
    if mass==0 then
        s.snowlipStage,s.snowlipBreakAmount,s.snowlipLow=nil,nil,nil
    elseif stage=="broken" then
        local low=min(s.snowlipLow or mass,mass)
        if mass>=1 and low<1 then
            s.snowlipStage,s.snowlipBreakAmount,s.snowlipLow="healed",nil,nil
        else
            s.snowlipLow=low
        end
    elseif mass<.75 then
        if stage=="armed" then s.snowlipStage=nil end
    elseif stage~="healed" then
        local gust=(s.kind=="wind" or s.kind=="storm") and (s.wind or 0)>=.4
            or s.snowGust and A.snowSlideReady(s)
        if stage=="armed" and gust then
            local settings=SkycoatDB
            if not A.profileClassEnabled("snowlip") or settings and settings.fractures==false then
                -- Consume this gust without leaving a latent gap on re-enable.
                s.snowlipStage=nil
                return
            end
            s.snowlipStage,s.snowlipBreakAmount,s.snowlipLow="broken",mass,mass
            s.snowlipBreaks=(s.snowlipBreaks or 0)+1
        elseif not stage and not gust then
            s.snowlipStage="armed"
        end
    end
end

local function snowPose(s)
    local amount,thaw=frozen(s,s.snow or 0)
    if s.snowGrowing and s.kind=="snow" then thaw=false end
    if not A.profileClassEnabled("snowlip") then return amount,thaw end
    local broken=s.snowlipStage=="broken"
    local repair
    if broken and s.snowlipLow then
        -- Four bins from 8/9 postpone the first repair until 11/12.
        -- Playback also requires the final landing pose of each cover.
        local start=max(8/9,s.snowlipLow)
        if amount>start then
            local step=math.floor(4*(amount-start)/(1-start))
            if step>0 then repair=min(3,step) end
        end
    end
    return amount,thaw,s.snowlipBreaks or 0,broken,s.snowlipBreakAmount,repair
end
A.registerProfileClass({
    id="snow", label="Settled snow", category="material",splitControl="snowlip",
    -- Healing follows the deposit even while its release is disabled.
    advance=advanceSnowLip,
    sample=snowPose,
})

add("snowfall","Falling snow","fast",channel("fall"),true)
add("ice","Ice and frost","material",function(s,settings)
    -- Packed snow has a thin crystalline contact even on a warm bezel.
    -- It cannot feed meltwater, release a plate or outlive the deposit.
    local contact=(not settings or settings.snow~=false) and A.profileClassEnabled("snow") and .36*(s.snow or 0) or 0
    return frozen(s,max(s.frost or 0,s.ice or 0,contact))
end,nil,"snow")
-- Solid glaze and breakable plates still require frozen water or snow.
local function frozenLoad(s)
    return max(s.ice or 0,min(s.frost or 0,s.snow or 0))
end
-- Let the thin rim appear first, then build out its seven exposed stages.
local function dryFringe(s)
    return min(1,max(0,((s.frost or 0)-.12)/.65))
end
add("icefringe","Frozen fringe","material",function(s)
    return frozen(s,max(frozenLoad(s),dryFringe(s)))
end)
local function snowdrift(s,settings)
    local wind=s.wind or 0
    -- Live snowfall drives wind up to .60. Keep the powder plume subdued
    -- there and reserve full strength for explicit gust and storm scenes.
    if s.kind=="snow" then wind=max(0,wind-.40)*1.8
    elseif s.kind~="wind" and s.kind~="storm" then return 0,false end
    if wind==0 or not A.snowSlideReady(s,settings) or thawing(s) then return 0,false end
    return min(1,s.snow or 0,wind),false
end
A.registerProfileClass({id="snowdrift",label="Blowing snow",category="fast",fade=true,
    particle=true,material="snow",companion="sand",sample=snowdrift})
add("meltwater","Meltwater","material",channel("melt"),true)
A.registerProfileClass({id="storm",label="Storm",category="fast",fade=true,sample=channel("charge"),
    steady=function(s,amount) return amount==(s.charge or 0) end})
-- W01 follows rain, snow and explicit wind or storm scenes. D01 owns sand.
local airWind=channel("airWind")
A.registerProfileClass({id="wind",label="Wind",category="fast",fade=true,sample=airWind,
    steady=function(s,amount) return amount==airWind(s) end})
-- The two finishes share a footprint. Cache eight steps around 4% wetness
-- and the deposit order independently of the ordinary mass thresholds.
function A.sandFinish(s)
    local mix=min(8,math.floor(max(0,s.wet or 0,s.thawFilm or 0)*100+.5))
    return s.sandOnTop and 16+mix or mix
end
local function dampSand(s,amount)
    return amount>0 and ((s.wet or 0)>.04 or (s.thawFilm or 0)>.04)
end
A.registerProfileClass({id="sand",label="Settled sand",category="material",
    sample=function(s)
        local amount=min(1,max(0,sandMass(s)))
        return amount,dampSand(s,amount)
    end,
    steady=function(s,amount,damp,_,_,pose)
        return amount==sandMass(s) and damp==dampSand(s,amount)
            and (not pose or amount==0 or pose==A.sandFinish(s))
    end,
})
-- Switch from sparse to dense showers when strong wind meets a deep deposit.
local function bareGust(s,amount)
    return amount>2/3 and sandMass(s)<=.5
end
-- Direction, gust artwork and flank support can all change independently
-- while the wind strength stays constant. Cache the three bits together.
function A.sandStormPose(s,bare,settings)
    return (s.sandWest and 1 or 0)+(bare and 2 or 0)+(A.sandSlideReady(s,settings) and 4 or 0)
end
A.registerProfileClass({id="sandstorm",label="Sandstorm",category="fast",companion="snow",fade=true,
    sample=function(s)
        local amount=s.blow or 0
        return amount,bareGust(s,amount)
    end,
    steady=function(s,amount,bare,_,_,pose,settings)
        return amount==(s.blow or 0) and bare==bareGust(s,amount)
            and (amount==0 or not pose or pose==A.sandStormPose(s,bare,settings))
    end,
})
add("fog","Fog","gentle",channel("mist"),true)
A.registerProfileClass({id="snowlip",label="Breakable snow ledges",category="material",
    advance=advanceSnowLip,sample=snowPose})

-- A split can only heal from newly deposited material. The low-water mark
-- survives weather changes and rebinding within the same UI session.
local function advancePlate(s,_,_freeze,warmth)
    if s.iceplateStage=="armed" and warmth==0 then return end
    local mass=frozenLoad(s)
    if mass==0 or mass<.15 and s.iceplateStage=="armed" then
        s.iceplateStage,s.iceplateLow=nil,nil
    elseif s.iceplateStage=="broken" then
        s.iceplateLow=min(s.iceplateLow or mass,mass)
        if mass>=1 and s.iceplateLow<1 then s.iceplateStage,s.iceplateLow="healed",nil end
    elseif s.iceplateStage=="armed" and thawing(s) then
        local settings=SkycoatDB
        if A.profileClassEnabled("iceplate") and not (settings and settings.fractures==false) then
            s.iceplateStage,s.iceplateLow="broken",mass
            s.iceplateBreaks=(s.iceplateBreaks or 0)+1
        else
            s.iceplateStage="healed"
        end
    elseif not s.iceplateStage and mass>=.75 and not thawing(s) then
        s.iceplateStage="armed"
    end
end

local function platePose(s)
    local mass,thaw=frozen(s,frozenLoad(s))
    if not A.profileClassEnabled("iceplate") then return mass,thaw end
    local broken=s.iceplateStage=="broken"
    local repair
    if broken and s.iceplateLow then
        -- Restore the attached edge first, then grow three successive facets.
        local start=max(.6,s.iceplateLow)
        if mass>start then
            local step=math.floor(4*(mass-start)/(1-start))
            if step>0 then repair=min(3,step) end
        end
    end
    return mass,thaw,s.iceplateBreaks or 0,broken,nil,repair
end
-- Standalone breakable plates and the I02 base use one material bank. The
-- latter remains visible and follows normal thaw when only I05 is switched off.
A.registerProfileClass({id="iceplate",label="Breakable ice plates",category="material",
    advance=advancePlate,sample=platePose})
A.registerProfileClass({id="glaze",label="Ice glaze",category="material",splitControl="iceplate",
    advance=advancePlate,sample=platePose,
    steady=function(s,amount,thaw,serial,broken)
        return amount==1 and not thaw and not broken and s.iceplateStage=="armed"
            and serial==(s.iceplateBreaks or 0) and s.melt==0
            and (s.ice==1 or s.snow==1 and s.frost==1)
    end})

-- Draw once at maturity. A weather change or a new subscriber must not
-- reroll the fracture or schedule any per-frame work on the hanging tip.
local function holdingTime(s)
    local cycle=A.hash(s.seed,506+(s.icicleBreaks or 0))
    return 6+(A.icicleMaxHold-6)*A.unit(cycle,cycle%65536)
end

local function growIcicle(s, dt, freeze)
    if dt<=0 then return end
    if not freeze then
        -- Standalone event playback has no preceding material step.
        local warmth
        freeze,warmth=A.profileWeatherPhase(s)
        if warmth>0 then return A.thawIcicle(s,dt,warmth) end
    end
    if freeze<=0 then return end
    local mass=s.icicle or 0
    if mass<1 then
        -- Rime feeds an exposed tip more slowly than direct precipitation.
        -- No rain, snow, ice plate or wet film is manufactured in clear air.
        local supply=max(s.rain or 0,s.fall or 0,s.melt or 0,.5*dryFringe(s))
        if supply<=0 then return end
        local grain=A.unit(s.seed,505)
        local rate=supply*freeze*(.009+.012*grain)/(.095+.078*grain)
        s.icicle=min(1,mass+dt*rate)
        -- Retain the serial for future hold rolls. Once the tip has grown
        -- out of its socket, thaw cannot uncover a previous break again.
        if mass<.15 and s.icicle>=.15 and (s.icicleBreaks or 0)>0 then s.icicleRestCleared=true end
        if s.icicle<1 then return end
        dt=max(0,dt-(1-mass)/rate)
    end
    local settings=SkycoatDB
    if settings and settings.fractures==false then return end
    s.icicleHold=(s.icicleHold or holdingTime(s))-dt
    if s.icicleHold<=0 then
        -- The authored I04 rest remains attached. Coalesce a long sleep
        -- into one release instead of replaying missed flights on wake.
        s.icicle,s.icicleHold,s.icicleRestCleared=.04,nil,nil
        s.icicleBreaks=(s.icicleBreaks or 0)+1
    end
end
A.registerProfileClass({
    id="icicle",label="Hanging and falling icicles",category="material",advance=growIcicle,
    sample=function(s)
        local amount = s.icicle or 0
        local serial=s.icicleBreaks or 0
        return amount, amount>0 and thawing(s), serial,
            serial>0 and not s.icicleRestCleared and amount>0 and amount<.15
    end,
})

local function lightning(s)
    local settings=SkycoatDB
    if s.kind=="storm" and settings and settings.blitz==true and not settings.reduced then
        return min(1,max(0,s.charge or 0)),false
    end
    return 0,false
end
A.registerProfileClass({
    id="lightning",label="Lightning",category="flash",fade=true,sample=lightning,
    steady=function(s,amount) return amount==0 and lightning(s)==0 end,
    -- Same 11.3-second storm period and seeded strike offset as the original.
    -- The driver wakes at the next boundary even for a single painted flash.
    pulse=function(s,clock)
        local phase=(clock+A.unit(s.seed or 1,17)*13)%11.3
        if phase<.45 then return true,phase,.45-phase end
        return false,phase,11.3-phase
    end,
})

A.builtinWeatherClasses=#A.profileClasses
