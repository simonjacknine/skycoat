local _, A = ...

A.weatherNames = {
    indoors="Indoors", clear="Clear", rain="Rain", snow="Snow", sand="Sandstorm", misc="Other",
    unknown="Unknown", storm="Storm", fog="Fog", frost="Frost", dew="Dew", wind="Wind",
}
A.levelNames = { "Light", "Moderate", "Heavy" }
-- Physical presentation relative to the original Immersive profile.
-- Wetness, lighting, animation envelopes and material opacity come from the scene.
A.effectProfiles = {
    { scale=.84, density=.84, reach=22, front=.84, pockets=1 },
    { scale=1,   density=1,   reach=22, front=1, pockets=2 },
    { scale=1.42, density=1.5, reach=34, front=1.65, pockets=4 },
}

-- A slot owns mass and brush history. Its latched shape chooses a location
-- along the available ledge each time new material starts to accumulate.
function A.depositLane(shape,salt,index,count)
    -- Neighbouring model sites come from the same linear random stream.
    -- Mix the upper bits into the salt before distributing those neighbours.
    local offset=math.floor(shape/8192)%65521
    return 1+(index-1+math.floor(A.unit(shape,salt+389+offset)*count))%count
end
A.period = { loop=5, schmelze=48 }
A.slots = 10
A.edgeSeam = .75
A.iceFallDepth = 66

local function smooth(x)
    x = math.max(0, math.min(1, x))
    return x*x*(3-2*x)
end
A.smooth = smooth

-- Realm minutes drive the artistic twilight stops. The native daylight flag
-- gently biases the mixing weights and can carry the palette on its own.
function A.light(minute, isDay)
    if not minute then
        return 0, isDay == true and 1 or 0, 0, isDay == false and 1 or 0
    end
    local m, dawn, day, dusk, moon = minute%1440, 0, 0, 0, 0
    if m<270 or m>=1350 then moon=1
    elseif m<390 then dawn=smooth((m-270)/120); moon=1-dawn
    elseif m<540 then day=smooth((m-390)/150); dawn=1-day
    elseif m<990 then day=1
    elseif m<1170 then dusk=smooth((m-990)/180); day=1-dusk
    else moon=smooth((m-1170)/180); dusk=1-moon end
    if isDay~=nil then
        local native = .12
        dawn,day,dusk,moon = dawn*(1-native),day*(1-native),dusk*(1-native),moon*(1-native)
        if isDay then day=day+native else moon=moon+native end
    end
    return dawn, day, dusk, moon
end

function A.sun(minute, isDay)
    local dawn, day, dusk = A.light(minute, isDay)
    return .33*dawn + day + .17*dusk
end

function A.loopScene(t)
    local night = .5-.5*math.cos(2*math.pi*(t%5)/5)
    return 1170+210*night, "rain", 2, 1-smooth(night)
end

-- Five-second capture. The retained film lags behind the rain by a fixed
-- phase so recording can start at any point, including on the very first frame.
function A.loopRainPose(t, rain)
    local phase=2*math.pi*(t%A.period.loop)/A.period.loop
    return .62*rain,.06+.32*rain,.018+.075*rain,.89+.11*math.cos(phase-.9)
end

function A.thawScene(t)
    local x=t%48
    if x<12 then return 1370,"snow",3,1 end
    if x<17 then return (1370+460*smooth((x-12)/5))%1440,"clear",nil,1 end
    if x<22 then return 390+390*smooth((x-17)/5),"clear",nil,1 end
    if x<42 then return 780,"clear",nil,1 end
    return 780+590*smooth((x-42)/6),"clear",nil,1
end

-- Slow study for capture. Times advance continuously while precipitation changes
-- the targets of the same material model used by live and manual modes.
A.period.lang=96
function A.longScene(t)
    local x=t%A.period.lang
    if x<12 then return 1170,"rain",3,.56+.44*A.smooth(x/6) end
    if x<24 then
        local w=A.smooth((x-12)/12)
        return 1170+210*w,"rain",3,1-w
    end
    if x<28 then return 1380,"clear",nil,1 end
    if x<46 then return 1380,"snow",3,A.smooth((x-28)/4) end
    if x<57 then return (1380+450*A.smooth((x-46)/11))%1440,"clear",nil,1 end
    if x<70 then return 390+390*A.smooth((x-57)/13),"clear",nil,1 end
    if x<81 then return 780+145*A.smooth((x-70)/11),"fog",3,A.smooth((x-70)/4) end
    if x<90 then return 925+95*A.smooth((x-81)/9),"sand",2,A.smooth((x-81)/4) end
    return 1020+150*A.smooth((x-90)/6),"rain",3,.56*A.smooth((x-90)/6)
end

-- The film supplies its own air so that it replays identically in every zone.
A.period.kanten=84
function A.contourScene(t)
    local x=t%A.period.kanten
    if x<10 then return 300+50*smooth(x/10),"clear",nil,1,nil,"cold" end
    if x<30 then return 350+50*smooth((x-10)/20),"snow",3,1,nil,"cold" end
    if x<42 then return 400+380*smooth((x-30)/12),"clear",nil,1,nil,"mild" end
    if x<56 then return 780+390*smooth((x-42)/14),"rain",3,1,nil,"mild" end
    if x<72 then return 1170+210*smooth((x-56)/16),"clear",nil,1,nil,"cold" end
    return (1380+720*smooth((x-72)/12))%1440,"clear",nil,1,nil,"mild"
end

-- Noon stays fixed so the transition from snow to glowing metal is visible
-- under the same light. The carried deposits advance continuously on each lap.
A.period.schmiede=84
local studyPlaces={[1426]="Dun Morogh",[1429]="Elwynn Forest",[1455]="Ironforge",[1452]="Winterspring",
    [1434]="Stranglethorn Vale",[1449]="Un'Goro Crater",[1446]="Tanaris"}
local function midday(zone,kind,level)
    local catalog=A.climateCatalog
    return 720,kind,level,1,true,catalog.maps[zone],studyPlaces[zone],catalog.ambientByMap and catalog.ambientByMap[zone]
end
function A.forgeScene(t)
    local x=t%A.period.schmiede
    local zone=x<28 and 1426 or (x<72 and 1455 or 1452)
    local kind=x<16 and "snow" or (x<24 and "rain" or "clear")
    return midday(zone,kind,kind~="clear" and 3 or nil)
end

A.period.klimawechsel=104
function A.ambientScene(t)
    local x=t%A.period.klimawechsel
    if x<28 then return midday(1434,"clear") end
    if x<48 then return midday(1449,"clear") end
    if x>=68 and x<88 then return midday(1446,"sand",x<76 and 1 or 3) end
    return midday(1446,"clear")
end

-- A single storm under unchanged midday light. Each pass keeps the sand
-- it has already deposited when the wind drops in the last twelve seconds.
A.period.sandsturm=64
function A.sandScene(t)
    local x=t%A.period.sandsturm
    if x<6 or x>=52 then return midday(1446,"clear") end
    if x<18 then return midday(1446,"sand",1) end
    if x<30 then return midday(1446,"sand",2) end
    return midday(1446,"sand",3)
end

-- One surface carries its deposits through the entire journey. The second
-- storm leaves time for an optional real mouse stroke before the rain.
A.period.material=128
function A.materialScene(t)
    local x=t%A.period.material
    if x<24 then return midday(1446,"sand",3) end
    if x<27 then return midday(1446,"rain",1) end
    if x<30 then return midday(1446,"clear") end
    if x<35 then return midday(1446,"rain",3) end
    if x<40 then return midday(1446,"clear") end
    if x<68 then return midday(1446,"sand",3) end
    if x<91 then return midday(1429,"rain",3) end
    if x<107 then return midday(1426,"rain",2) end
    if x<114 then return midday(1426,"clear") end
    return midday(1455,"clear")
end
