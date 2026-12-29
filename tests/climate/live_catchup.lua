local C=dofile("tests/client.lua")
C.weather={type=2,intensity=.283}
SkycoatDB={enabled=true,effectSetupComplete=true}
local A=C.load()
dofile("tests/fixtures/material_profile_fixture.lua")(A)
C.advance(0)
local profile={humidity=.95,sand=.08,fog=.24}
A.readZoneClimate=function() return -7,"Test zone","map",profile end
C.hour,C.minute,C.day=3,16,false
C.event("ZONE_CHANGED")
local reference=A.restoreWeatherState(A.saveWeatherState(A.runtime.real),1)

-- Inspect the inputs as the driver drains its in-memory queue, including
-- the zero-duration transition between the old and new weather.
local advance=A.advanceWeather
local stamp,count,snowSteps,rainSwitch=nil,0,0,0
A.advanceWeather=function(state,minute,kind,level,gain,dt,day,thermal,ambient,power)
    if state==A.runtime.real then
        if dt>0 then
            if stamp~=C.clock then stamp,count=C.clock,0 end
            count=count+1
            assert(count<=2,"a frame executed more than two outer model steps")
        end
        if kind=="snow" then
            assert(power==.283,"queued snow inherited the latest reading")
            assert(dt==1.5 and minute==196 and day==false and thermal==-7)
            assert(ambient.humidity==.95 and ambient.sand==.08 and ambient.fog==.24)
            snowSteps=snowSteps+1
        elseif kind=="rain" and dt==0 then
            assert(power==.91)
            assert(snowSteps==80)
            rainSwitch=rainSwitch+1
        end
    end
    return advance(state,minute,kind,level,gain,dt,day,thermal,ambient,power)
end
C.clock=120
C.hour,C.minute,C.day=12,0,nil
A.readZoneClimate=function() return nil end
C.weather={type=1,intensity=.91}
C.event("WEATHER_CHANGED")
assert(snowSteps==2 and A.liveWorkPending() and rainSwitch==0)
profile.humidity,profile.fog=0,nil
for i=1,80 do A.advanceWeather(reference,196,"snow",1,1,1.5,false,-7,{humidity=.95,sand=.08,fog=.24},.283) end
A.advanceWeather(reference,720,"rain",3,1,0,nil,"unlocated",nil,.91)
for i=1,120 do
    C.clock=C.clock+.125
    C.event("WEATHER_CHANGED")
    A.advanceWeather(reference,720,"rain",3,1,.125,nil,"unlocated",nil,.91)
end
assert(snowSteps==80 and rainSwitch==1 and not A.liveWorkPending())
local function match(a,b,path)
    if type(a)=="table" then
        assert(type(b)=="table",path)
        for k,v in pairs(a) do match(v,b[k],path.."."..tostring(k)) end
        for k in pairs(b) do assert(a[k]~=nil,path.."."..tostring(k)) end
    elseif type(a)=="number" then
        assert(math.abs(a-b)<1e-8,path.." differs")
    else assert(a==b,path) end
end
match(reference,A.runtime.real,"world")
print("Budgeted weather catch-up preserves historical inputs within the current session.")
