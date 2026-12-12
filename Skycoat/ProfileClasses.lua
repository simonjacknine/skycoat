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

function A.profileClassEnabled(id)
    local settings=A.profileSettings or SkycoatDB
    local saved=type(settings)=="table" and settings.profileClasses
    return type(saved)~="table" or saved[id]~=false
end

function A.setProfileClassEnabled(id,enabled)
    assert(byID[id] and type(enabled)=="boolean","invalid profile class setting")
    if A.interruptBenchmarkPreview then A.interruptBenchmarkPreview() end
    if A.profileClassEnabled(id)==enabled then return end
    if type(SkycoatDB)~="table" then SkycoatDB={} end
    if type(SkycoatDB.profileClasses)~="table" then SkycoatDB.profileClasses={} end
    SkycoatDB.profileClasses[id]=enabled
    if A.profileClassChanged then A.profileClassChanged(id,enabled) end
    if A.refreshOptions then A.refreshOptions() end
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
    assert(not spec.material or source and source.category=="material" and not source.particle,
        "particle material must be a registered deposit")
    local low,high=spec.start or 0,spec.full or 1
    assert(A.finite(low) and A.finite(high) and low>=0 and high<=1 and low<high,"invalid particle range")
    local inverse=1/(high-low)
    local runoff=spec.thaw==true
    assert(not runoff or source,"thaw requires a deposit")
    A.registerProfileClass({
        id=spec.id,label=spec.label,category="fast",fade=true,particle=true,
        material=spec.material,fragments=spec.fragments==true,
        sample=function(s)
            local key=signals[s.kind]
            local signal=key and s[key]
            if not A.finite(signal) then signal=0 end
            if not source then return min(1,max(0,signal)),false end
            if signal<=0 and not (runoff and (s.melt or 0)>0) then return 0,false end
            local mass,thaw=source.sample(s)
            if not A.finite(mass) or mass<=low then return 0,false end
            if thaw then signal=runoff and A.finite(s.melt) and s.melt or 0 end
            return min(1,(mass-low)*inverse)*min(1,max(0,signal)),false
        end,
    })
end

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
local function add(id,label,category,sample,fade)
    A.registerProfileClass({id=id,label=label,category=category,sample=sample,fade=fade})
end

-- The world model keeps precipitation, its remaining wet film and actual
-- meltwater separate. Only a frozen deposit can supply the latter.
add("rain","Rain","fast",channel("rain"),true)
A.registerProfileClass({
    id="rainfilm",label="Water film",category="material",
    steady=function(s,amount)
        return amount==0 and (s.wet or 0)==0 and (s.thawFilm or 0)==0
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
        if stage=="armed" and gust then
            local settings=A.profileSettings or SkycoatDB
            if settings and settings.fractures==false then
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
    if not A.profileClassEnabled("snowlip") then return amount,thaw end
    local broken=s.snowlipStage=="broken"
    local repair
    if broken and s.snowlipLow then
        -- Only the final growth pose has the complete backing for the
        -- three intermediate repair masks of a nine-stage snow bank.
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
    advance=function(s)
        if A.profileClassEnabled("snowlip") then advanceSnowLip(s) end
    end,
    sample=snowPose,
})

add("snowfall","Falling snow","fast",channel("fall"),true)
add("ice","Ice and frost","material",function(s) return frozen(s,max(s.frost or 0,s.ice or 0)) end)
-- A dry frost can whiten the rim. Glaze and pendants need frozen water or snow.
local function frozenLoad(s)
    return max(s.ice or 0,min(s.frost or 0,s.snow or 0))
end
add("icefringe","Frozen fringe","material",function(s)
    return frozen(s,frozenLoad(s))
end)
local function snowdrift(s)
    local wind=s.wind or 0
    -- Live snowfall drives wind up to .60. Keep the powder plume subdued
    -- there and reserve full strength for explicit gust and storm scenes.
    if s.kind=="snow" then wind=max(0,wind-.40)*1.8
    elseif s.kind~="wind" and s.kind~="storm" then return 0,false end
    if wind==0 or thawing(s) then return 0,false end
    return min(1,s.snow or 0,wind),false
end
A.registerProfileClass({id="snowdrift",label="Blowing snow",category="fast",fade=true,
    particle=true,material="snow",sample=snowdrift})
add("meltwater","Meltwater","material",channel("melt"),true)
add("storm","Storm","fast",channel("charge"),true)
add("wind","Wind","fast",channel("wind"),true)
add("sand","Settled sand","material",function(s) return min(1,max(0,s.dust or 0,s.drift or 0)),false end)
add("sandstorm","Sandstorm","fast",channel("blow"),true)
add("fog","Fog","gentle",channel("mist"),true)
A.registerProfileClass({id="snowlip",label="Breakable snow ledges",category="material",
    advance=advanceSnowLip,sample=snowPose})

-- A split can only heal from newly deposited material. The low-water mark
-- survives weather changes, rebinding and reload. No timer regenerates ice.
local function advancePlate(s,_,_freeze,warmth)
    if s.iceplateStage=="armed" and warmth==0 then return end
    local mass=frozenLoad(s)
    if mass==0 or mass<.15 and s.iceplateStage=="armed" then
        s.iceplateStage,s.iceplateLow=nil,nil
    elseif s.iceplateStage=="broken" then
        s.iceplateLow=min(s.iceplateLow or mass,mass)
        if mass>=1 and s.iceplateLow<1 then s.iceplateStage,s.iceplateLow="healed",nil end
    elseif s.iceplateStage=="armed" and thawing(s) then
        local settings=A.profileSettings or SkycoatDB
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

-- Frozen moisture at the exposed lip collects until the pendant reaches its
-- seeded breaking load, the same material trigger as the original runoff lip.
-- Only this normalized load and its release serial survive a save or rebind.
local function growIcicle(s, dt, freeze, warmth)
    local cold = s.cold or 0
    if not s.surfaceC then freeze,warmth=max(0,(cold-.34)/.66),max(0,(.58-cold)/.58)
    elseif not freeze then freeze,warmth=A.profileWeatherPhase(s) end
    local moisture = max(s.rain or 0, s.fall or 0, s.melt or 0, s.kind=="frost" and (s.frost or 0) or 0)
    local mass = s.icicle or 0
    if mass==0 and moisture*freeze==0 then return end
    local grain = A.unit(s.seed, 505)
    local threshold = .095 + .078*grain
    local retained = mass * math.exp(-dt*.12*warmth)
    if warmth>0 and retained<.0005 then retained=0 end
    local melted = (mass-retained)*threshold
    mass = retained + dt*moisture*freeze*(.009+.012*grain)/threshold
    local releases = math.floor(mass)
    s.icicleBreaks = (s.icicleBreaks or 0) + releases
    mass = mass - releases
    s.icicle = mass
    return melted
end
A.registerProfileClass({
    id="icicle",label="Hanging and falling icicles",category="material",advance=growIcicle,
    sample=function(s)
        local amount = s.icicle or 0
        return amount, amount>0 and thawing(s), s.icicleBreaks or 0, (s.icicleBreaks or 0)>0 and amount<.15
    end,
})

A.registerProfileClass({
    id="lightning",label="Lightning",category="flash",fade=true,
    sample=function(s)
        local settings=A.profileSettings or SkycoatDB
        if s.kind=="storm" and settings and settings.blitz and not settings.reduced then
            return min(1,max(0,s.charge or 0)),false
        end
        return 0,false
    end,
    -- Same 11.3-second storm period and seeded strike offset as the original.
    -- The driver wakes at the next boundary even for a single painted flash.
    pulse=function(s,clock)
        local phase=(clock+A.unit(s.seed or 1,17)*13)%11.3
        if phase<.45 then return true,phase,.45-phase end
        return false,phase,11.3-phase
    end,
})
