local _, P = ...

P.period = { loop=5, schmelze=48 }

function P.loopScene(t)
    local night = .5-.5*math.cos(2*math.pi*(t%P.period.loop)/P.period.loop)
    return 1170+210*night, "rain", 2, 1-P.smooth(night)
end

-- Five-second capture. The retained film lags behind the rain by a fixed
-- phase so recording can start at any point, including on the very first frame.
function P.loopRainPose(t, rain)
    local phase=2*math.pi*(t%P.period.loop)/P.period.loop
    return .62*rain,.06+.32*rain,.018+.075*rain,.89+.11*math.cos(phase-.9)
end

function P.thawScene(t)
    local x=t%P.period.schmelze
    if x<12 then return 1370,"snow",3,1 end
    if x<17 then return (1370+460*P.smooth((x-12)/5))%1440,"clear",nil,1 end
    if x<22 then return 390+390*P.smooth((x-17)/5),"clear",nil,1 end
    if x<42 then return 780,"clear",nil,1 end
    return 780+590*P.smooth((x-42)/6),"clear",nil,1
end

-- Slow study for capture. Times advance continuously while precipitation changes
-- the targets of the same material model used by live and manual modes.
P.period.lang=96
function P.longScene(t)
    local x=t%P.period.lang
    if x<12 then return 1170,"rain",3,.56+.44*P.smooth(x/6) end
    if x<24 then
        local w=P.smooth((x-12)/12)
        return 1170+210*w,"rain",3,1-w
    end
    if x<28 then return 1380,"clear",nil,1 end
    if x<46 then return 1380,"snow",3,P.smooth((x-28)/4) end
    if x<57 then return (1380+450*P.smooth((x-46)/11))%1440,"clear",nil,1 end
    if x<70 then return 390+390*P.smooth((x-57)/13),"clear",nil,1 end
    if x<81 then return 780+145*P.smooth((x-70)/11),"fog",3,P.smooth((x-70)/4) end
    if x<90 then return 925+95*P.smooth((x-81)/9),"sand",2,P.smooth((x-81)/4) end
    return 1020+150*P.smooth((x-90)/6),"rain",3,.56*P.smooth((x-90)/6)
end

-- The film supplies its own air so that it replays identically in every zone.
P.period.kanten=84
function P.contourScene(t)
    local x=t%P.period.kanten
    if x<10 then return 300+50*P.smooth(x/10),"clear",nil,1,nil,"cold" end
    if x<30 then return 350+50*P.smooth((x-10)/20),"snow",3,1,nil,"cold" end
    if x<42 then return 400+380*P.smooth((x-30)/12),"clear",nil,1,nil,"mild" end
    if x<56 then return 780+390*P.smooth((x-42)/14),"rain",3,1,nil,"mild" end
    if x<72 then return 1170+210*P.smooth((x-56)/16),"clear",nil,1,nil,"cold" end
    return (1380+720*P.smooth((x-72)/12))%1440,"clear",nil,1,nil,"mild"
end

-- Noon stays fixed so the transition from snow to glowing metal is visible
-- under the same light. The carried deposits advance continuously on each lap.
P.period.schmiede=84
local studyPlaces={[1426]="Dun Morogh",[1429]="Elwynn Forest",[1455]="Ironforge",[1452]="Winterspring",
    [1434]="Stranglethorn Vale",[1449]="Un'Goro Crater",[1446]="Tanaris"}
local function midday(zone,kind,level)
    local temperature,ambient=P.climate(zone)
    return 720,kind,level,1,true,temperature,studyPlaces[zone],ambient
end
function P.forgeScene(t)
    local x=t%P.period.schmiede
    local zone=x<28 and 1426 or (x<72 and 1455 or 1452)
    local kind=x<16 and "snow" or (x<24 and "rain" or "clear")
    return midday(zone,kind,kind~="clear" and 3 or nil)
end

P.period.klimawechsel=104
function P.ambientScene(t)
    local x=t%P.period.klimawechsel
    if x<28 then return midday(1434,"clear") end
    if x<48 then return midday(1449,"clear") end
    if x>=68 and x<88 then return midday(1446,"sand",x<76 and 1 or 3) end
    return midday(1446,"clear")
end

-- A single storm under unchanged midday light. Each pass keeps the sand
-- it has already deposited when the wind drops in the last twelve seconds.
P.period.sandsturm=64
function P.sandScene(t)
    local x=t%P.period.sandsturm
    if x<6 or x>=52 then return midday(1446,"clear") end
    if x<18 then return midday(1446,"sand",1) end
    if x<30 then return midday(1446,"sand",2) end
    return midday(1446,"sand",3)
end

-- One surface carries its deposits through both storms and into the rain.
P.period.material=128
function P.materialScene(t)
    local x=t%P.period.material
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
