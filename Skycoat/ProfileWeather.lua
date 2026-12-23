-- Shared scalar weather for prepared palettes. Each material tick is independent
-- of the number of registered frames, layers, texture phases and UI elements.
local _, A = ...
local min, max, exp = math.min, math.max, math.exp
local approach = A.approach
A.icicleMaxHold=18
local fractions = {"snow","fall","frost","ice","wet","rain","dust","blow","wind","airWind","charge","mist","melt","thawFilm","cold","icicle"}
local function normalized(n)
    return A.finite(n) and min(1,max(0,n)) or 0
end
-- Only known, empty scenes can sleep until the next live poll. A custom
-- class may depend on elapsed time even when all stock channels are dry.
function A.weatherAtRest(s,input)
    if s.kind~="clear" or input.kind~="clear" then return false end
    for i=A.builtinWeatherClasses+1,#A.profileClasses do
        if not A.profileClasses[i].idleWhenDry then return false end
    end
    local air,ambient=input.thermal,input.ambient
    if type(air)~="number" or air<=0 or not s.surfaceC or s.climateMemory or math.abs(s.surfaceC-air)>.01
        or ambient and ((ambient.sand or 0)>0 or (ambient.fog or 0)>0) then return false end
    for i=1,#fractions do if s[fractions[i]]~=0 then return false end end
    return true
end
function A.newWeatherState(seed)
    local s={seed=seed,kind=false,age=0,episode=0,windX=0,icicleBreaks=0}
    for _,field in ipairs(fractions) do s[field]=0 end
    return s
end

local recede,thinDeposit,tipRate=A.recede,A.thinDeposit,A.icicleThawRate
local function thawDuration(mass,rate)
    if mass<=thinDeposit then return mass/(thinDeposit*rate) end
    return (1+math.log(mass/thinDeposit))/rate
end

-- Convolve the melt flux from recede() with a draining water channel.
-- A thick layer sheds exponentially, then at a fixed rate until exhausted.
-- Water released near the start of a long pause has already drained.
local function retainedWater(mass,rate,dt,drain)
    if mass<=0 then return 0 end
    local cross=mass>thinDeposit and math.log(mass/thinDeposit)/rate or 0
    local untilThin=min(cross,dt)
    local result=0
    if untilThin>0 then
        local delta=drain-rate
        local remaining=exp(-rate*untilThin)
        local integral=math.abs(delta)<.000001 and untilThin*remaining
            or (remaining-exp(-drain*untilThin))/delta
        result=mass*rate*integral*exp(-drain*(dt-untilThin))
    end
    if cross<dt then
        local flux=thinDeposit*rate
        local finish=min(dt,cross+min(mass,thinDeposit)/flux)
        result=result+flux/drain*(1-exp(-drain*(finish-cross)))*exp(-drain*(dt-finish))
    end
    return result
end
local function runoff(snow,frost,ice,tip,weight,warmth,dt,drain)
    local rate=.10*warmth
    return retainedWater(snow,rate,dt,drain)+retainedWater(frost,rate,dt,drain)
        +retainedWater(ice,rate,dt,drain)+weight*retainedWater(tip,tipRate*warmth,dt,drain)
end

local function settleSnow(old,snowfall,sticking,thawRate,retain,dt)
    if snowfall==0 then
        local remaining=recede(old,retain,thawRate*dt,thinDeposit)
        return remaining,old-remaining
    end
    local settling=.065*snowfall*sticking
    -- Without thaw, even light snowfall can fill the bank. Intensity
    -- controls how long it takes, including during a long catch-up.
    if thawRate==0 then return approach(old,1,settling,dt),0 end
    local remaining=old*retain
    if remaining>=snowfall then return remaining,old-remaining end
    -- If the weather lightens, the older bank must thaw down to the new
    -- coverage before incoming flakes can fill it again.
    local start=min(old,snowfall)
    if start<old then dt=dt-math.log(old/start)/thawRate end
    local rate=settling+thawRate
    -- Integrate settling and thaw together even during a long catch-up.
    local final=approach(start,snowfall*settling/rate,rate,dt)
    local thawed=(settling*snowfall*dt+start-final)*thawRate/rate
    return final,old-start+max(0,thawed)
end

-- Pick the motif once per deposit. Keep the first draw of the old seed sequence.
local function newCoverSeed(s)
    return A.hash(A.hash(s.seed,s.episode+A.moduleSalts.player),1)
end

-- Solve film' = source - (drain + freeze) * film for the entire interval.
-- Only the integral of the freezing term can become new glaze, including
-- during a long sleep with continuous rain on an already frozen surface.
local function freezeFilm(old,source,drain,freeze,dt)
    if old==0 and source==0 then return 0,0 end
    local rate=drain+freeze
    local target=source/rate
    local film=target+(old-target)*exp(-rate*dt)
    local frozen=freeze*max(0,target*dt+(old-film)/rate)
    if source==0 and film<.00025 then film=0 end
    return min(1,film),frozen
end

function A.advanceWeather(s,minute,kind,level,gain,dt,day,air,ambient,power)
    s.coldShelter=kind=="indoors" and type(air)=="number" and air<0
    if s.kind~=kind then
        s.kind,s.age,s.episode=kind,0,s.episode+1
        s.pattern=A.hash(s.seed,s.episode)
        s.windBearing=2*A.unit(s.pattern,603)-1
        -- A manual change publishes the new kind before the next tick.
        if kind=="sand" then s.airWind=0 end
    end
    if dt<=0 then return end
    s.age=s.age+dt
    local input=A.weatherInputs(minute,day,kind,level,gain,power)
    A.updateWeatherTemperature(s,air,kind,input.sun,dt,input.snow)
    local freeze,warmth,sticking=A.profileWeatherPhase(s)
    if s.surfaceC and not s.climateMemory then s.cold=min(1,max(0,-s.surfaceC/12)) end
    s.fall=approach(s.fall,input.snow,1.05,dt)
    s.rain=approach(s.rain,input.rain,1.3,dt)
    s.wind=approach(s.wind,input.wind,.8,dt)
    s.windX=s.wind*s.windBearing
    s.charge=approach(s.charge,input.storm,1,dt)
    -- A location supplies a floor for the same H02 layer. Do not stack
    -- opacity or feed fog back into wetness, wind or precipitation.
    local fog=ambient and (kind~="indoors" or ambient.indoorFog) and ambient.fog or 0
    s.mist=approach(s.mist,max(input.mist,fog),.6,dt)

    local thawRate=.10*warmth
    local retain=exp(-thawRate*dt)
    local thaw
    local oldSnow,oldTip,oldFrost,oldIce=s.snow,s.icicle,s.frost,s.ice
    s.snow,thaw=settleSnow(s.snow,input.snow,sticking,thawRate,retain,dt)
    if warmth>0 then
        s.frost=recede(oldFrost,retain,thawRate*dt,thinDeposit)
        s.ice=recede(oldIce,retain,thawRate*dt,thinDeposit)
        thaw=thaw+(oldFrost-s.frost)+(oldIce-s.ice)
        if input.snow>0 and s.snow<.00025 then thaw=thaw+s.snow; s.snow=0 end
    end
    -- Warm metal can produce runoff while the blanket is still growing.
    -- Only a net loss should turn its artwork toward thaw.
    if s.snow~=oldSnow then s.snowGrowing=s.snow>oldSnow or nil end
    if s.snow==0 and s.coverSeed then
        -- The snow class can be disabled while the last deposit melts.
        s.coverSeed,s.snowlipStage,s.snowlipBreakAmount,s.snowlipLow=nil,nil,nil,nil
    elseif s.snow>0 and not s.coverSeed then
        s.coverSeed=newCoverSeed(s)
    end
    if warmth>0 and s.icicle>0 then thaw=thaw+A.thawIcicle(s,dt,warmth) end
    s.frost=approach(s.frost,1,.032*freeze,dt)
    -- A rising strong W01 band is a gust, sustained snowfall is not.
    local nextAir=approach(s.airWind,input.airWind,1.3,dt)
    s.snowGust=input.snow>=.8 and s.airWind<.50 and nextAir>=.50 and oldSnow>=.75 and warmth==0 or nil
    local additional=A.advanceProfileEvents and A.advanceProfileEvents(s,dt,freeze,warmth) or 0
    thaw=thaw+additional
    local liquid=thaw/dt+.065*input.snow*(1-sticking)
    local weight
    if dt>1 and input.snow==0 and thawRate>0 and thaw>0 and additional==0 then
        weight=oldTip>0 and A.icicleWeight(s) or 0
        local flow=runoff(oldSnow,oldFrost,oldIce,oldTip,weight,warmth,dt,.55)
        s.melt=min(1,s.melt*exp(-.55*dt)+6*.55*flow)
        if s.melt<.00025 then s.melt=0 end
    else
        s.melt=approach(s.melt,min(1,6*liquid),.55,dt)
    end
    -- R04 follows the flow. R03 retains some of that water after runoff ends.
    -- Keep it separate from rain and never feed a fading R04 signal back into ice.
    if freeze>0 then
        local rainIce,thawIce
        s.wet,rainIce=freezeFilm(s.wet,.3*input.rain,input.rain>0 and .3 or .012,.20*freeze,dt)
        s.thawFilm,thawIce=freezeFilm(s.thawFilm,.55*liquid,.012,.20*freeze,dt)
        s.ice=min(1,s.ice+rainIce+thawIce)
    elseif input.rain==0 and warmth>0 then
        if s.wet>0 then s.wet=recede(s.wet,exp(-.14*dt),.14*dt,.04) end
    else
        s.wet=approach(s.wet,input.rain,input.rain>0 and .3 or .14,dt)
    end
    if freeze==0 and (s.thawFilm>0 or liquid>0) then
        local drain=.065
        if weight~=nil then
            local film=runoff(oldSnow,oldFrost,oldIce,oldTip,weight,warmth,dt,drain)
            s.thawFilm=min(1,s.thawFilm*exp(-drain*dt)+.55*film)
            if s.thawFilm<.00025 then s.thawFilm=0 end
        else
            s.thawFilm=min(1,approach(s.thawFilm,.55*liquid/drain,drain,dt))
        end
    end
    -- Only the time *after* the final source has gone can dry the last film.
    -- A single catch-up step can span both melting and evaporation.
    if (s.thawFilm>0 or s.melt>0) and warmth>0 and input.snow==0 and s.snow+s.ice+s.frost+s.icicle==0 then
        local dryFor=dt
        if thaw>0 then
            local deepest=max(oldSnow,oldFrost,oldIce)
            dryFor=max(0,dt-max(thawDuration(deepest,thawRate),thawDuration(oldTip,tipRate*warmth)))
        end
        -- Drying and drainage act together. Sum the ordinary 0.1 s
        -- deductions with their own decay rather than subtracting them twice.
        if dryFor>.1 then
            s.thawFilm=max(0,s.thawFilm-.0035*(1-exp(-.065*dryFor))/(1-exp(-.0065)))
            s.melt=max(0,s.melt-.0025*(1-exp(-.55*dryFor))/(1-exp(-.055)))
        else
            s.thawFilm=max(0,s.thawFilm-.035*dryFor)
            s.melt=max(0,s.melt-.025*dryFor)
        end
    end
    if s.ice==0 and (s.snow==0 or s.frost==0) then
        s.iceplateStage,s.iceplateLow=nil,nil
    end
    -- Only dry, exposed ground supplies loose dust. A real sandstorm can
    -- still deposit grains on a wet rim as the rain gives way to wind.
    local ground=ambient and kind~="indoors" and kind~="unknown" and kind~="misc"
        and input.rain==0 and input.snow==0 and s.wet==0 and s.thawFilm==0
        and min(1/8,.2*normalized(ambient.sand)) or 0
    -- Zero-intensity readings can retain the previous precipitation type.
    -- Use D01 alone on dry desert ground. Its light drift never contributes
    -- to precipitation, fog or the mass of a storm deposit.
    local desert=A.sandyGround(ambient) and (kind=="clear" or kind=="sand"
        or (kind=="rain" or kind=="snow") and input.power==0)
    local drift=desert and ground>0 and input.sand==0 and .20 or input.sand
    s.blow=input.airWind>0 and 0 or approach(s.blow,drift,1.12,dt)
    s.airWind=(desert or kind=="sand") and 0 or nextAir
    if drift>0 then s.sandWest=s.windBearing<0
    elseif s.blow==0 then s.sandWest=nil end
    local sand=max(input.sand,ground)
    local erosion=kind=="indoors" and .04 or .003+.08*input.rain
    local oldDust=s.dust
    -- A thin layer becomes visible within seconds but stays below the
    -- second stage, even over long intervals with no new storm.
    local settling=.04*sand
    -- A weak storm must supply at least the same initial flux as dry ground.
    if desert and ground>0 then settling=max(settling,.04*ground/sand) end
    s.dust=approach(oldDust,sand,oldDust<sand and settling or erosion,dt)
    -- Keep the stacking order through weather changes until material lands.
    -- Fresh flakes still bury grit when the bank is already at its cap.
    if s.dust==0 or s.snow>oldSnow or (s.snow==1 and input.snow>0 and sticking>0)
        or (s.snow==0 and input.sand==0 and s.frost+s.ice>oldFrost+oldIce) then
        s.sandOnTop=nil
    elseif s.dust>oldDust and s.snow+s.frost+s.ice>0 then
        s.sandOnTop=true
    end
end

function A.saveWeatherState(s)
    local data={version=4}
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

local function restoreCover(s,data)
    if s.snow==0 then
        s.snowlipStage,s.snowlipBreakAmount=nil,nil
        return
    end
    local seed=data.coverSeed
    if not A.finite(seed) or seed<1 or seed>=2147483647 then
        s.coverSeed=newCoverSeed(s)
        s.snowlipBreakAmount=nil
        return
    end
    seed=math.floor(seed)
    if data.version==4 then
        s.coverSeed=seed
        if data.snowlipStage=="healed" then s.snowlipStage="healed" end
        if s.snowlipStage=="broken" and s.snowlipBreakAmount then
            local low=A.finite(data.snowlipLow) and normalized(data.snowlipLow) or s.snowlipBreakAmount
            s.snowlipLow=min(low,s.snowlipBreakAmount,s.snow)
        end
        return
    end

    -- Older saves rotated motifs every three intervals. Resolve the last
    -- motif once and ignore a fracture belonging to a previous one.
    local interval=12+8*A.unit(seed,701)
    local time=A.finite(data.coverTime) and max(0,data.coverTime) or 0
    local generation=restoreCounter(time/interval/3,0)
    s.coverSeed=A.hash(seed,generation+1)
    local brokenAt=data.coverBreakTime
    if data.version~=3 or not A.finite(brokenAt) or brokenAt>time
        or brokenAt/interval<3*generation or brokenAt/interval>=3*generation+2 then
        s.snowlipBreakAmount=nil
    end
end

function A.restoreWeatherState(data,seed)
    if type(data)~="table" or not A.finite(data.seed) or data.seed<1 or data.seed>2147483646
        or not A.weatherNames[data.kind] then
        return A.newWeatherState(seed)
    end
    local s=A.newWeatherState(math.floor(data.seed))
    s.kind,s.episode=data.kind,restoreCounter(data.episode,1)
    s.coldShelter=s.kind=="indoors" and data.coldShelter==true
    s.pattern=A.hash(s.seed,s.episode)
    s.windBearing=2*A.unit(s.pattern,603)-1
    for _,field in ipairs(fractions) do s[field]=normalized(data[field]) end
    if s.kind=="sand" or s.blow>0 then s.airWind=0 end
    if s.dust>0 and data.sandOnTop==true then s.sandOnTop=true end
    if s.blow>0 then s.sandWest=data.sandWest==true or data.sandWest==nil and s.windBearing<0 end
    s.snowGrowing=s.snow>0 and data.snowGrowing==true or nil
    s.windX=s.wind*s.windBearing
    s.age=A.finite(data.age) and max(0,data.age) or 0
    s.surfaceC=A.finite(data.surfaceC) and data.surfaceC or nil
    s.climateMemory=A.finite(data.climateMemory) and normalized(data.climateMemory) or nil
    s.icicleBreaks=restoreCounter(data.icicleBreaks,0)
    if s.icicleBreaks>0 and (data.icicleRestCleared==true or s.icicle==0 or s.icicle>=.15) then
        s.icicleRestCleared=true
    end
    if s.icicle==1 and A.finite(data.icicleHold) and data.icicleHold>0 and data.icicleHold<=A.icicleMaxHold then
        s.icicleHold=data.icicleHold
    end
    for _,id in ipairs({"iceplate","snowlip"}) do
        local stage,serial=id.."Stage",id.."Breaks"
        if data[stage]=="armed" or data[stage]=="broken" then s[stage]=data[stage] end
        if data[serial]~=nil then s[serial]=restoreCounter(data[serial],0) end
        local mass=data[id.."BreakAmount"]
        if s[stage]=="broken" and A.finite(mass) and mass>0 and mass<=1 then s[id.."BreakAmount"]=mass end
    end
    if data.iceplateStage=="healed" then s.iceplateStage="healed" end
    if s.iceplateStage=="broken" and A.finite(data.iceplateLow) then
        s.iceplateLow=normalized(data.iceplateLow)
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
    restoreCover(s,data)
    return s
end
