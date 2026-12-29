local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
C.weather={type=1,intensity=20}
for _,broken in ipairs({1,"x",{true,{},30},{10,30,20},{10,0/0,30}}) do
    SkycoatDB.calibration.rain=broken
    C.command("status")
    C.command("measure")
    assert(A.runtime.live.clientLevel==1 and C.messages[#C.messages]:find("Light is used",1,true))
end
SkycoatDB.calibration=1
C.command("status")
C.command("measure")
assert(A.runtime.live.clientLevel==1)
for i,strength in ipairs({"light","moderate","heavy"}) do
    C.weather.intensity=i*10
    C.command("measure "..strength)
end
assert(A.runtime.live.clientLevel==3)
C.command("test day dew heavy")
assert(A.runtime.mode=="live" and C.messages[#C.messages]:find("climate",1,true))
