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
    local freeze=max(0,(s.cold-.42)/.58)
    local warmth=max(0,1-s.cold/.42)
    local sticking=1
    if s.surfaceC then
        freeze,warmth,sticking=A.weatherPhase(s.surfaceC,s.climateMemory,freeze,warmth)
        if not s.climateMemory then s.cold=min(1,max(0,-s.surfaceC/12)) end
    end
    s.fall=approach(s.fall,input.snow,1.05,dt)
    s.rain=approach(s.rain,input.rain,1.3,dt)
    s.blow=approach(s.blow,input.sand,1.12,dt)
    s.wind=approach(s.wind,input.wind,.8,dt)
    s.windX=s.wind*s.windBearing
    s.charge=approach(s.charge,input.storm,1,dt)
    s.mist=approach(s.mist,input.mist,.6,dt)

    local previous=s.snow+s.frost+s.ice
    local retain=exp(-.10*warmth*dt)
    s.snow,s.frost,s.ice=s.snow*retain,s.frost*retain,s.ice*retain
    if warmth>0 then
        if s.snow<.00025 then s.snow=0 end
        if s.frost<.00025 then s.frost=0 end
        if s.ice<.00025 then s.ice=0 end
    end
    local thaw=max(0,previous-(s.snow+s.frost+s.ice))
    if A.advanceProfileEvents then thaw=thaw+(A.advanceProfileEvents(s,dt) or 0) end
    local liquid=thaw/dt+.065*input.snow*(1-sticking)
    s.melt=approach(s.melt,min(1,6*liquid),.55,dt)
    s.snow=approach(s.snow,1,.065*input.snow*sticking,dt)
    s.frost=approach(s.frost,1,.032*freeze,dt)
    s.wet=approach(s.wet,input.rain,input.rain>0 and .3 or .14,dt)
    local glaze=min(1-s.ice,s.wet*(1-exp(-.12*freeze*dt)))
    s.ice=s.ice+glaze
    s.wet=s.wet-glaze
    local sand=max(input.sand,ambient and normalized(ambient.sand)*.2 or 0)
    if sand>0 then s.dust=approach(s.dust,1,.04*sand,dt)
    else s.dust=approach(s.dust,0,kind=="indoors" and .04 or .003+.08*input.rain,dt) end
end

function A.saveWeatherState(s)
    local data={version=2}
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

function A.restoreWeatherState(data,seed)
    if type(data)~="table" or not A.finite(data.seed) or data.seed<1 or data.seed>2147483646
        or not A.weatherNames[data.kind] or not A.finite(data.episode) or data.episode<1 then
        return A.newWeatherState(seed)
    end
    local s=A.newWeatherState(math.floor(data.seed))
    s.kind,s.episode=data.kind,math.floor(data.episode)
    s.pattern=A.hash(s.seed,s.episode)
    s.windBearing=2*A.unit(s.pattern,603)-1
    for _,field in ipairs(fractions) do s[field]=normalized(data[field]) end
    s.windX=s.wind*s.windBearing
    s.age=A.finite(data.age) and max(0,data.age) or 0
    s.surfaceC=A.finite(data.surfaceC) and data.surfaceC or nil
    s.climateMemory=A.finite(data.climateMemory) and normalized(data.climateMemory) or nil
    s.icicleBreaks=A.finite(data.icicleBreaks) and max(0,math.floor(data.icicleBreaks)) or 0
    if type(data.sites)=="table" then
        s.snow=oldMean(data.sites,"snow",1)
        s.frost=oldMean(data.sites,"frost",1)
        s.dust=oldMean(data.sites,"dust",1)
        s.ice=oldMean(data.sites,"wet",4)
        -- The old wet bank mixes rain and humidity; only rain has provenance.
        s.wet=s.rain
    end
    return s
end
