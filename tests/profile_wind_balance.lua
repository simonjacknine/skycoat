local _,A=dofile("tests/player_winter_fixture.lua")(6257)
local wind
for _,def in ipairs(A.profileClasses) do if def.id=="wind" then wind=def.sample end end
local s=A.newWeatherState(6257)
local function step(kind,level,dt)
    A.advanceWeather(s,720,kind,level,1,dt,true,18)
    return wind(s)
end
assert(step("sand",3,60)==0)
assert(step("rain",1,0)==0,"old sand gust turned into a rain squall")
local light=step("rain",1,.1)
assert(light>0 and light<.01 and step("rain",1,10)<.032)
assert(step("storm",3,10)==1 and step("clear",nil,0)==1)
local tail=step("clear",nil,.1)
assert(tail>.7 and tail<1 and wind(A.restoreWeatherState(A.saveWeatherState(s)))==tail)
assert(step("clear",nil,12)==0)
