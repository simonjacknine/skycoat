-- Shared scalar weather for prepared palettes. Each material tick is independent
-- of the number of registered frames, layers, texture phases and UI elements.
local _, A = ...
local min, max, exp = math.min, math.max, math.exp
local approach = A.approach
local fractions = {"snow","fall","frost","ice","wet","rain","dust","blow","wind","charge","mist","melt","cold","icicle"}
local function normalized(n)
    return A.finite(n) and min(1,max(0,n)) or 0
end
function A.newWeatherState(seed)
    local s={seed=seed,kind=false,age=0,episode=0,windX=0,icicleBreaks=0}
    for _,field in ipairs(fractions) do s[field]=0 end
    return s
end

local function settleSnow(old,snowfall,sticking,thawRate,retain,dt)
    local remaining=old*retain
    if remaining>=snowfall then return remaining,old-remaining end
    -- If the weather lightens, the older bank must thaw down to the new
    -- coverage before incoming flakes can fill it again.
    local start=min(old,snowfall)
    if start<old then dt=dt-math.log(old/start)/thawRate end
    local settling=.065*snowfall*sticking
    local rate=settling+thawRate
    -- Integrate settling and thaw together even during a long catch-up.
    local final=approach(start,snowfall*settling/rate,rate,dt)
    local thawed=(settling*snowfall*dt+start-final)*thawRate/rate
    return final,old-start+max(0,thawed)
end

function A.advanceWeather(s,minute,kind,level,gain,dt,day,air,ambient)
    if s.kind~=kind then
        s.kind,s.age,s.episode=kind,0,s.episode+1
        s.pattern=A.hash(s.seed,s.episode)
        s.windBearing=2*A.unit(s.pattern,603)-1
    end
    if dt<=0 then return end
    if A.countBenchmark then A.countBenchmark("Weather model steps",1) end
    s.age=s.age+dt
    local input=A.weatherInputs(minute,day,kind,level,gain)
    A.updateWeatherTemperature(s,air,kind,input.sun,dt)
    local freeze,warmth,sticking=A.profileWeatherPhase(s)
    if s.surfaceC and not s.climateMemory then s.cold=min(1,max(0,-s.surfaceC/12)) end
    s.fall=approach(s.fall,input.snow,1.05,dt)
    s.rain=approach(s.rain,input.rain,1.3,dt)
    s.blow=approach(s.blow,input.sand,1.12,dt)
    s.wind=approach(s.wind,input.wind,.8,dt)
    s.windX=s.wind*s.windBearing
    s.charge=approach(s.charge,input.storm,1,dt)
    s.mist=approach(s.mist,input.mist,.6,dt)

    local thawRate=.10*warmth
    local retain=exp(-thawRate*dt)
    local thaw
    local oldSnow=s.snow
    s.snow,thaw=settleSnow(s.snow,input.snow,sticking,thawRate,retain,dt)
    -- Count material time only while this weather can deposit snow. A warm
    -- front drains the visible covers in place.
    if input.snow>0 and sticking>0 and s.snow>0 and (warmth==0 or s.snow>=oldSnow) then
        if not s.coverSeed then s.coverSeed=A.hash(s.seed,s.episode+A.moduleSalts.player) end
        s.coverTime=(s.coverTime or 0)+dt
    end
    local previous=s.frost+s.ice
    s.frost,s.ice=s.frost*retain,s.ice*retain
    if warmth>0 then
        if s.snow<.00025 then thaw=thaw+s.snow; s.snow=0 end
        if s.frost<.00025 then s.frost=0 end
        if s.ice<.00025 then s.ice=0 end
    end
    if s.snow==0 then s.coverTime,s.coverSeed=nil,nil end
    thaw=thaw+max(0,previous-(s.frost+s.ice))
    if A.advanceProfileEvents then thaw=thaw+(A.advanceProfileEvents(s,dt) or 0) end
    local liquid=thaw/dt+.065*input.snow*(1-sticking)
    s.melt=approach(s.melt,min(1,6*liquid),.55,dt)
    s.frost=approach(s.frost,1,.032*freeze,dt)
    s.wet=approach(s.wet,input.rain,input.rain>0 and .3 or .14,dt)
    local glaze=min(1-s.ice,s.wet*(1-exp(-.12*freeze*dt)))
    s.ice=s.ice+glaze
    s.wet=s.wet-glaze
    local ground=ambient and .2*normalized(ambient.sand)*(1-input.rain)^2 or 0
    local sand=max(input.sand,ground)
    local erosion=kind=="indoors" and .04 or .003+.08*input.rain
    s.dust=approach(s.dust,sand,s.dust<sand and .04*sand or erosion,dt)
end

function A.saveWeatherState(s)
    local data={version=3}
    for k,v in pairs(s) do data[k]=v end
    return data
end

local function oldMean(sites,name,column)
    local bank=sites[name]
    if type(bank)~="table" then return 0 end
    local total=0
    for i=1,A.slots do
        local entry=bank[i]
        if type(entry)=="table" then total=total+normalized(entry[column]) end
    end
    return total/A.slots
end

local function restoreCounter(n,initial)
    if A.finite(n) and n>=initial and n<=2147483646 then return math.floor(n) end
    return initial
end

function A.restoreWeatherState(data,seed)
    if type(data)~="table" or not A.finite(data.seed) or data.seed<1 or data.seed>2147483646
        or not A.weatherNames[data.kind] then
        return A.newWeatherState(seed)
    end
    local s=A.newWeatherState(math.floor(data.seed))
    s.kind,s.episode=data.kind,restoreCounter(data.episode,1)
    s.pattern=A.hash(s.seed,s.episode)
    s.windBearing=2*A.unit(s.pattern,603)-1
    for _,field in ipairs(fractions) do s[field]=normalized(data[field]) end
    s.windX=s.wind*s.windBearing
    s.age=A.finite(data.age) and max(0,data.age) or 0
    if A.finite(data.coverSeed) and data.coverSeed>=1 and data.coverSeed<2147483647
        and A.finite(data.coverTime) and data.coverTime>=0 then
        s.coverSeed,s.coverTime=math.floor(data.coverSeed),data.coverTime
    end
    -- A saved fracture from the overlapping covers has no single matching variant.
    if data.version==3 and A.finite(data.coverBreakTime) and data.coverBreakTime>=0 then
        s.coverBreakTime=data.coverBreakTime
    end
    s.surfaceC=A.finite(data.surfaceC) and data.surfaceC or nil
    s.climateMemory=A.finite(data.climateMemory) and normalized(data.climateMemory) or nil
    s.icicleBreaks=restoreCounter(data.icicleBreaks,0)
    for _,id in ipairs({"iceplate","snowlip"}) do
        local stage,serial=id.."Stage",id.."Breaks"
        if data[stage]=="armed" or data[stage]=="broken" then s[stage]=data[stage] end
        if data[serial]~=nil then s[serial]=restoreCounter(data[serial],0) end
        local mass=data[id.."BreakAmount"]
        if s[stage]=="broken" and A.finite(mass) and mass>0 and mass<=1 then s[id.."BreakAmount"]=mass end
    end
    if type(data.sites)=="table" then
        s.snow=oldMean(data.sites,"snow",1)
        s.frost=oldMean(data.sites,"frost",1)
        s.dust=oldMean(data.sites,"dust",1)
        s.ice=oldMean(data.sites,"wet",4)
        -- The old film mixed rain and humidity. Keep only the amount
        -- supported by both the saved film and the rain signal.
        s.wet=min(oldMean(data.sites,"wet",1),s.rain)
    end
    if s.snow>0 and not s.coverSeed then
        s.coverSeed=A.hash(s.seed,s.episode+A.moduleSalts.player)
        s.coverTime=12+8*A.unit(s.coverSeed,701)
    end
    return s
end
