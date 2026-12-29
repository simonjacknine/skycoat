-- Same timestamped input, only the subscriber timeline changes.
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local R=A.runtime
local temp,water
for _,definition in ipairs(A.profileClasses) do
    if definition.id=="rainfilm" then water=definition.sample end
end
A.readZoneClimate=function() return temp, "Zone", "map" end
local function run(kind,duration)
    C.weather={type=kind,intensity=1}
    C.event("WEATHER_CHANGED")
    C.run(duration,10)
end
local function sample(c,seconds,sleep)
    R.real=A.newWeatherState(6257)
    R.realAt=GetTime() -- isolate the new sample from the previous driver deadline
    temp=c[1]
    run(c[2],c[3])
    temp=c[4]
    run(c[5],0)
    if sleep then C.command("off"); assert(R.paused) end
    C.run(seconds,10)
    if sleep then C.command("on") end
    C.run(.6,60)
    assert(not A.liveWorkPending())
    return R.real
end
for _,c in ipairs({{30,1,80,-4,0},{30,0,80,-4,2},{-18,2,150,5,0},{-12,2,150,6,1},{-20,2,150,2,0},{-18,2,150,40,0}}) do
    for _,seconds in ipairs({1,5,11,30,45,120}) do
        local a,b=sample(c,seconds,false),sample(c,seconds,true)
        local _,dryA=water(a)
        local _,dryB=water(b)
        if c[4]==2 and seconds==120 then assert(dryA and dryB,"a long thaw kept emitting fresh water") end
        for _,id in ipairs({"snow","wet","frost","ice","thawFilm","melt"}) do
            assert(math.abs(a[id]-b[id])<.01,
                ("%d C after %ds %s awake %.5f sleep %.5f"):format(c[4],seconds,id,a[id],b[id]))
        end
    end
end
