-- Real input loop, registered palettes and material state, no calibration.
local indoors=false
function IsIndoors() return indoors end
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local l,s=A.runtime.live,A.runtime.real
local function weather(id,raw)
    C.weather={type=id,intensity=raw}
    C.event("WEATHER_CHANGED")
end
local function near(x,y) assert(math.abs(x-y)<.001,tostring(x).." ~= "..y) end
A.readZoneClimate=function() return 18,"Elwynn","map" end
weather(1,.283)
C.run(10)
near(s.rain,.283)
assert(l.level==1 and l.source=="native" and not SkycoatDB.calibration.rain)
C.command("status")
assert(C.messages[#C.messages]:find("28.3%",1,true))
local episode=s.episode
weather(1,.52)
C.run(8)
near(s.rain,.52)
-- A change inside the same label still has to reach the simulation on poll.
C.weather.intensity=.61
C.run(12)
near(s.rain,.61)
assert(l.level==2 and s.episode==episode)
weather(1,1)
C.run(10)
near(s.rain,1)
assert(l.level==3 and s.episode==episode and s.charge==0)
weather(1,0)
C.run(10)
assert(s.rain==0 and s.kind=="rain" and l.power==0)
weather(3,.82)
C.run(12)
near(s.blow,.82)
indoors=true
C.event("ZONE_CHANGED_INDOORS")
C.run(12)
assert(l.power==0 and l.raw==.82 and l.kind=="indoors" and s.blow==0)
indoors=false
A.readZoneClimate=function() return -12,"Dun Morogh","map" end
weather(2,.97)
C.run(30)
near(s.fall,.97)
assert(s.snow>.7 and s.wind>.4)
-- Only the measured weather type is overridden. Returning to native
-- mode does not delete the user's reference points.
local ref={.2,.4,.6}
SkycoatDB.calibration.snow=ref
weather(2,.6)
C.run(9)
assert(l.source=="manual" and l.level==3)
near(s.fall,1)
weather(2,.5)
C.run(12)
near(s.fall,.81)
weather(2,.6)
C.command("measure auto")
C.run(9)
assert(l.source=="native" and ref[3]==.6)
near(s.fall,.6)
C.command("measure manual")
assert(l.source=="manual")
weather(1,.52)
assert(l.source=="native" and l.level==2)
C.command("test night rain moderate")
C.run(12)
near(A.runtime.sim.rain,.62)
near(s.rain,.52)
for id,kind in ipairs({"rain","snow"}) do
    local field=id==1 and "rain" or "fall"
    C.command("test night "..kind.." 17%")
    assert(A.runtime.manual.kind==kind and A.runtime.manual.level==1)
    assert(C.messages[#C.messages]:find("17%",1,true))
    for _,p in ipairs({17,39,40,52,69,70,83,100,0}) do
        if p~=17 then C.command("intensity "..p.."%") end
        C.run(12)
        near(A.runtime.sim[field],p/100)
        near(s.rain,.52)
        local expected=p>0 and (p<40 and 1 or p<70 and 2 or 3) or nil
        assert(A.runtime.manual.level==expected and A.runtime.manual.power==p/100)
    end
    C.command("intensity 56%")
    C.command("time day")
    C.command("temperature cold")
    for _,bad in ipairs({"101%","-1%","inf%","32.5%","12","%"}) do
        C.command("intensity "..bad)
        C.command("test night "..kind.." "..bad)
        assert(A.runtime.manual.power==.56)
    end
    C.command("intensity moderate")
    assert(A.runtime.manual.level==2 and A.runtime.manual.power==nil)
    C.command("test day "..kind.." 0%")
    assert(A.runtime.manual.power==0 and A.runtime.manual.level==nil)
end
for _,kind in ipairs({"snow","rain"}) do
    for _,refs in ipairs({{10,20,30},{30,20,10}}) do
        local dir=refs[3]>refs[1] and 1 or -1
        for i,power in ipairs({.32,.32,.47,.62,.81,1,1}) do
            local raw=refs[2]+(i-4)*5*dir
            local calibration={[kind]=refs}
            local level,source=A.weatherLevel(kind,raw,calibration)
            near(A.weatherPower(kind,level,raw,source,calibration),power)
        end
    end
end
C.command("live")
-- Do not apply a new reading retroactively across sleep even when both
-- readings carry the same UI label. Nor should the change roll a new seed.
weather(1,.38)
C.run(12)
local beforeEpisode=s.episode
near(s.rain,.38)
C.command("off")
C.weather.intensity=.65
C.run(120)
C.command("on")
C.run(.25)
assert(l.power==.65 and l.level==2 and s.episode==beforeEpisode and s.rain<.25)
for _,kind in ipairs({0,4,91}) do
    weather(kind,.99)
    assert(l.power==0)
end
print("Native continuous intensity, polling, indoor masking, saved overrides and test isolation passed.")
