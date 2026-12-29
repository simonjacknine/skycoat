local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local s=A.runtime.real
local map=1426
A.readZoneClimate=function() return A.climateCatalog.maps[map],"Test","map",A.climateCatalog.ambientByMap[map] end
local function run(m,id,t,power)
    map=m
    C.weather={type=id,intensity=power or 1}
    C.event("ZONE_CHANGED_NEW_AREA")
    C.run(t,30)
end
run(1426,2,160)
assert(s.snow==1 and not s.snowlipBreaks)
run(1451,0,1)
assert(s.sandOnTop and not A.snowSlideReady(s))
run(1426,2,60)
assert(s.snow==1 and s.dust>0 and not s.sandOnTop and A.snowSlideReady(s))
for _,d in ipairs(A.profileClasses) do
    if d.id=="snowdrift" or d.id=="snowslide" then assert(d.sample(s)>0) end
end
run(1426,2,5,.5)
run(1426,2,5,.8)
assert(s.snowlipBreaks==1 and s.snow==1)
run(1426,2,5,.4)
run(1426,2,20,1)
assert(s.snowlipBreaks==1 and s.snow==1)
local zero=A.newWeatherState(17)
for i=1,100 do A.advanceWeather(zero,720,"snow",nil,1,1,1,"unlocated",nil,0) end
assert(zero.snow==0 and zero.frost==0 and zero.icicle==0 and zero.cold==0)
A.advanceWeather(zero,720,"snow",nil,1,10,1,-12,nil,0)
assert(zero.frost>0 and zero.snow==0)
