local _, A = ...
local exp, max, min = math.exp, math.max, math.min
A.moduleKeys={"minimap","tracker","player","target","actionbar","xp","next","nextbar"}
A.moduleSalts={minimap=593,tracker=943,player=1493,target=2251,actionbar=3491,next=4253,nextbar=4937,xp=5741}
-- The eight numbered bars share one settings switch.
A.edgeSettings={minimapHeader="minimap",nextpicker="next"}
A.moduleSalts.nextpicker=8521
A.minimapControls={"minimapTracking","minimapCalendar","minimapAddons"}
for _,key in ipairs(A.minimapControls) do A.edgeSettings[key]="minimap" end
A.actionBarNames={actionbar="MainActionBar"}
function A.moduleSettingKey(key) return A.edgeSettings[key] or key end
for i,name in ipairs({"MultiBarBottomLeft","MultiBarBottomRight","MultiBarRight","MultiBarLeft","MultiBar5","MultiBar6","MultiBar7"}) do
    local key="actionbar"..(i+1)
    A.actionBarNames[key]=name
    A.edgeSettings[key]="actionbar"
    A.moduleSalts[key]=6203+307*i
end
A.actionCaps={actioncapleft="LeftEndCap",actioncapright="RightEndCap"}
-- These strips use the action bar switch, without their own simulation.
A.actionUtilities={actionmenu="MicroMenu",actionbags="BagsBar"}
for key in pairs(A.actionUtilities) do A.edgeSettings[key]="actionbar" end
for i,key in ipairs({"actioncapleft","actioncapright"}) do
    A.edgeSettings[key]="actionbar"
    A.moduleSalts[key]=8849+331*i
end
-- All chat windows share one settings switch.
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

local strength = { .32, .62, 1 }
function A.levelPower(level) return strength[level] or 0 end
function A.sandyGround(profile)
    return profile and A.finite(profile.sand) and profile.sand>=.5
end
local function approach(value, target, rate, dt)
    if value==target then return target end
    local v=target+(value-target)*exp(-rate*dt)
    if math.abs(target-v)<.00025 then return target end
    return v
end
A.approach=approach

-- A thin deposit loses its last layer at the rate it had at the crossover.
-- Match both value and slope, including a tick that crosses the boundary.
-- This reaches zero without dumping a whole epsilon of ice into one frame.
local function recede(mass,retain,exposure,edge)
    if mass==0 or exposure==0 then return mass end
    if mass<=edge then return max(0,mass-edge*exposure) end
    local remaining=mass*retain
    if remaining>=edge then return remaining end
    return max(0,edge*(1+math.log(mass/edge)-exposure))
end
A.recede=recede
A.thinDeposit,A.icicleThawRate=.1,.12

-- Existing tips belong to the surface, even when no palette draws them.
function A.icicleWeight(s) return .095+.078*A.unit(s.seed,505) end
function A.thawIcicle(s,dt,warmth)
    local mass=s.icicle or 0
    if mass<=0 or warmth<=0 or dt<=0 then return 0 end
    local exposure=dt*A.icicleThawRate*warmth
    local retained=recede(mass,exp(-exposure),exposure,A.thinDeposit)
    s.icicle,s.icicleHold=retained,nil
    if retained==0 and (s.icicleBreaks or 0)>0 then s.icicleRestCleared=true end
    return (mass-retained)*A.icicleWeight(s)
end

-- Positive drive melts a deposit. Negative drive freezes it. A fading zone
-- temperature and the weather-only estimate blend across loading screens.
function A.weatherPhase(celsius,memory,weatherFreeze,weatherWarmth)
    local drive=celsius/(5+math.abs(celsius))
    local above=max(0,celsius)
    local sticking=exp(-above*above/36)
    local remaining=1
    if memory then
        local blended=drive*memory+(weatherWarmth-weatherFreeze)*(1-memory)
        remaining=drive>0 and min(memory,max(0,blended)/drive) or 0
        sticking=1-(1-sticking)*remaining
        drive=blended
    end
    return max(0,-drive),max(0,drive),sticking,remaining
end

function A.profileWeatherPhase(s)
    -- In a frozen passage, stop thaw immediately but let warm metal cool
    -- naturally before it can grow fresh frost or refreeze the remaining film.
    if s.coldShelter and (s.surfaceC or 0)>=0 then return 0,0,1 end
    local cold=s.cold or 0
    local freeze,warmth=max(0,(cold-.42)/.58),max(0,1-cold/.42)
    if s.surfaceC then return A.weatherPhase(s.surfaceC,s.climateMemory,freeze,warmth) end
    return freeze,warmth,1
end

local function updateSurfaceTemperature(s,air,kind,sun,dt,snowfall)
    if type(air)=="number" and math.abs(air)<math.huge then
        -- The surface takes time to reach the new air temperature. A legacy
        -- cold cue can carry residual chill into the first modeled zone.
        local retain=exp(-.21*dt)
        local previous=s.surfaceC or -12*s.cold
        s.surfaceC=previous*retain+air*(1-retain)
        s.climateMemory=nil
        return true
    end
    local coldAir=air=="cold" or (air~="mild" and (kind=="snow" and snowfall~=0 or kind=="frost"))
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

-- The read loop supplies realm minutes and weather once for every material.
-- Reuse this small input snapshot across fixed simulation steps and previews.
local targets={}
local function weatherTargets(minute,day,kind,level,gain,power)
    if targets.minute~=minute or targets.day~=day then
        targets.minute,targets.day=minute,day
        targets.sun=nil
    end
    if not targets.sun then
        targets.sun=A.sun(minute,day)
    end
    -- Live readings are already continuous. Authored scenes keep their
    -- discrete level and animated gain, including a zero gain at rest.
    power=power or A.levelPower(level)*(gain or 1)
    if targets.kind~=kind or targets.power~=power then
        targets.kind,targets.power=kind,power
        targets.rain=(kind=="rain" or kind=="storm") and power or 0
        targets.snow=kind=="snow" and power or 0
        targets.sand=kind=="sand" and min(1,max(0,power)) or 0
        targets.storm=kind=="storm" and power or 0
        targets.wind=max(.55*targets.rain,.60*targets.snow,.95*targets.sand,targets.storm,kind=="wind" and power or 0)
        -- W01 follows the continuous reading, independent of the three
        -- precipitation labels and the force used to move loose material.
        if kind=="rain" or kind=="snow" then
            targets.airWind=power>=.8 and strength[kind=="rain" and 3 or 2]
                or power>=.5 and strength[1] or 0
        else
            targets.airWind=kind=="sand" and 0 or targets.wind
        end
        targets.mist=max(.13*targets.rain,.16*targets.snow,.65*targets.sand,.23*targets.storm,kind=="fog" and power or 0)
    end
    return targets
end

A.weatherInputs=weatherTargets
A.updateWeatherTemperature=updateSurfaceTemperature
