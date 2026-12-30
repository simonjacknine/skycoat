local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local R=A.runtime
local function read(id,p)
    C.weather={type=id,intensity=p}
    C.event("WEATHER_CHANGED")
end
for id,field in ipairs({"rain","fall","blow"}) do
    for _,p in ipairs({0,.499}) do
        for _,cmd in ipairs({"time night","temperature mild","humidity 10","climate Dun Morogh"}) do
            C.command("live")
            read(id,p)
            C.command(cmd)
            assert(R.mode=="test" and R.manual.power==p,cmd)
            C.run(12)
            assert(math.abs(R.sim[field]-p)<.001 and R.sim.airWind==0,field)
            C.command("time night")
            assert(R.manual.power==p)
            C.command("intensity moderate")
            assert(R.manual.power==nil and R.manual.level==2)
        end
    end
end
C.command("live")
read(1,.2)
local refs=SkycoatDB.calibration
refs.snow={.2,.3,.4}
refs.rain={.1,.4,.7}
C.command("measure reset")
assert(refs.rain==nil and refs.snow[1]==.2 and R.live.source=="native")
for i,level in ipairs({"light","moderate","heavy"}) do
    read(1,1-i*.25)
    C.command("measure "..level)
end
assert(R.live.source=="manual" and R.live.level==3 and refs.rain[1]>.5)
