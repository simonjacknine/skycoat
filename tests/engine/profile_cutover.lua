local C=dofile("tests/client.lua")
local A=C.load()
assert(not A.newState and not A.newOverhang and not A.resolveEdges and not A.newSurface)
assert(not A.runtime.real.sites)
local driver
for _,frame in ipairs(C.frames) do
    if frame.events.WEATHER_CHANGED then driver=frame; break end
end
local advance=A.advanceWeather
local modelSteps=0
function A.advanceWeather(state,minute,kind,level,gain,dt,...)
    if state==A.runtime.sim and dt>0 then modelSteps=modelSteps+1 end
    return advance(state,minute,kind,level,gain,dt,...)
end
local observed=C.observeProfiles(A)
C.run(3,60)
assert(observed.steps==0 and observed.resolutions==0 and not driver:GetScript("OnUpdate"),"missing artwork must sleep")
dofile("tests/fixtures/material_profile_fixture.lua")(A)
C.command("test night snow heavy")
C.run(1,60)
assert(A.profileRenderer:isBound("minimap"))
for i=0,200,10 do
    C.command("simulation "..i)
    C.run(.2,20)
    modelSteps=0
    C.run(1,20)
    assert(modelSteps==i/5,("preview %d%%: %d material steps"):format(i,modelSteps))
end
local bound=observed.resolutions
assert(bound>0,"observer missed the initial profile resolution")
C.command("weather rain")
C.command("temperature mild")
C.run(1,60)
observed.stop()
assert(observed.resolutions==bound,"weather changes must leave existing attachments alone")
A.registerWeatherProfile("minimap","clock-fixture",nil)
C.run(1,60)
assert(not A.profileRenderer:isBound("minimap") and not driver:GetScript("OnUpdate"))
-- Replay the identical live input interval at each rate. Native weather
-- reads can split one material interval, so use the measured 100% reference.
local liveSteps={}
for percent=0,200,10 do
    SkycoatDB={simulationSpeed=percent}
    local client=dofile("tests/client.lua")
    local addon=client.load()
    dofile("tests/fixtures/material_profile_fixture.lua")(addon)
    client.run(1,20)
    local live=client.observeProfiles(addon)
    client.run(10,20)
    live.stop()
    liveSteps[percent]=live.steps
end
assert(liveSteps[100]>0 and liveSteps[0]==0)
for percent=10,200,10 do
    assert(math.abs(liveSteps[percent]-liveSteps[100]*percent/100)<1,percent)
end
print("Packaged cutover, idle path, fixed anchors and all 21 live and preview simulation rates verified.")
