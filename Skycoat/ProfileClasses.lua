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
add("rainfilm","Rainwater film","material",channel("wet"))
local function advanceBreakable(s, mass, release, stageKey, serialKey, massKey)
    local stage=s[stageKey]
    if mass<.15 then
        s[stageKey],s[massKey]=nil,nil
        if stageKey=="snowlipStage" then s.coverBreakTime=nil end
    elseif stage=="armed" and release(s) then
        s[stageKey],s[massKey]="broken",mass
        if stageKey=="snowlipStage" then s.coverBreakTime=s.coverTime end
        s[serialKey]=(s[serialKey] or 0)+1
    elseif not stage and mass>=.75 and not release(s) then
        s[stageKey]="armed"
    end
end

local function snowRelease(s)
    return (s.kind=="wind" or s.kind=="storm") and (s.wind or 0)>=.4
end

A.registerProfileClass({
    id="snow", label="Settled snow", category="material",
    advance=function(s)
        if A.profileClassEnabled("snowlip") then
            advanceBreakable(s,s.snow or 0,snowRelease,"snowlipStage","snowlipBreaks","snowlipBreakAmount")
        end
    end,
    sample=function(s)
        local amount,thaw=frozen(s,s.snow or 0)
        if A.profileClassEnabled("snowlip") then
            return amount,thaw,s.snowlipBreaks or 0,s.snowlipStage=="broken",s.snowlipBreakAmount
        end
        return amount,thaw
    end,
})

add("snowfall","Falling snow","fast",channel("fall"),true)
add("ice","Ice and frost","material",function(s) return frozen(s,max(s.frost or 0,s.ice or 0)) end)
add("meltwater","Meltwater","material",channel("melt"),true)
add("storm","Storm","fast",channel("charge"),true)
add("wind","Wind","fast",channel("wind"),true)
add("sand","Settled sand","material",function(s) return min(1,max(0,s.dust or 0,s.drift or 0)),false end)
add("sandstorm","Sandstorm","fast",channel("blow"),true)
add("fog","Fog","gentle",channel("mist"),true)
-- These optional classes use the existing material banks. Only a built-up
-- deposit can release; the remaining edge must clear before it can build again.
local function breakableDeposit(id,label,massOf,release)
    local stageKey,serialKey,massKey=id.."Stage",id.."Breaks",id.."BreakAmount"
    A.registerProfileClass({
        id=id,label=label,category="material",
        advance=function(s)
            advanceBreakable(s,massOf(s),release,stageKey,serialKey,massKey)
        end,
        sample=function(s)
            local mass,thaw=frozen(s,massOf(s))
            return mass,thaw,s[serialKey] or 0,s[stageKey]=="broken"
        end,
    })
end

breakableDeposit("iceplate","Breakable ice plates",
    function(s) return max(s.ice or 0,s.frost or 0) end, thawing)
breakableDeposit("snowlip","Breakable snow ledges",function(s) return s.snow or 0 end,snowRelease)

-- Frozen moisture at the exposed lip collects until the pendant reaches its
-- seeded breaking load, the same material trigger as the original runoff lip.
-- Only this normalized load and its release serial survive a save or rebind.
local function growIcicle(s, dt)
    local cold = s.cold or 0
    local freeze,warmth
    if s.surfaceC then freeze,warmth=A.profileWeatherPhase(s)
    else freeze,warmth=max(0,(cold-.34)/.66),max(0,(.58-cold)/.58) end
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
