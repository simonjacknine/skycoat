-- Real input loop, registered palettes and material state, no calibration.
local indoors=false
function IsIndoors() return indoors end
local C,A=dofile("tests/player_winter_fixture.lua")(6257)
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
