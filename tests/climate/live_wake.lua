local indoors=false
function IsIndoors() return indoors end
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
A.readZoneClimate=function() return -12,"Test","map" end
local s=A.runtime.real
local function sleep(kind)
    C.weather={type=kind,intensity=1}
    C.event("WEATHER_CHANGED")
    C.run(16.2)
    C.command("off")
    assert(A.runtime.paused)
end
sleep(2)
assert(s.snow>0)
indoors=true
local reads=C.reads
C.run(90)
assert(C.reads==reads)
C.command("on")
C.run(.2)
assert(s.kind=="indoors" and s.snow<.001,"wake replayed stale snowfall indoors")
for _,cmd in ipairs({"status","measure","live","climate","speed 90","simulation 90"}) do
    indoors=false
    sleep(2)
    local episode=s.episode
    indoors=true
    C.run(90)
    C.command(cmd)
    C.command("on")
    C.run(.3)
    assert(s.episode==episode+1 and s.snow<.001,"stale interval before "..cmd)
end
C.command("simulation 100")
SkycoatDB.calibration.snow={.1,.5,.9}
indoors=false
sleep(2)
local episode=s.episode
C.weather.intensity=.1
C.run(90)
C.command("on")
C.run(.3)
assert(s.episode==episode and A.runtime.live.level==1)
sleep(2)
local loading=true
A.readZoneClimate=function()
    if loading then return nil,nil,nil,nil,true end
    return 18,"Test","map"
end
local frozen=s.snow
C.run(90)
C.command("on")
C.run(.25)
assert(A.runtime.wakePending and s.snow==frozen)
loading=false
C.run(.3)
assert(not A.runtime.wakePending and s.snow<.001,"wake applied stale climate during lookup")
A.readZoneClimate=function() return -12,"Test","map" end
indoors=false
sleep(0)
C.weather={type=3,intensity=1}
C.run(90)
C.command("on")
C.run(.2)
assert(s.kind=="sand" and s.dust<.01,"wake backdated a newly discovered storm")
sleep(2)
local deposit=s.snow
C.run(30)
C.command("on")
C.run(.2)
assert(s.snow>deposit,"consistent snowfall did not advance")
sleep(2)
C.command("simulation 0")
deposit=s.snow
indoors=true
C.run(90)
C.command("on")
C.run(.3)
assert(A.runtime.live.indoors and s.snow==deposit)
