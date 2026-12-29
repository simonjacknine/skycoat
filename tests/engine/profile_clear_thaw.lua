-- The manual clear preview must retire even the last wet pixel with motion
-- paused. A stopped simulation, in contrast, preserves the current deposit.
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local driver=A.profileRenderer
C.command("effect immersive")
C.command("speed 0")
C.command("test 19:30 rain moderate")
C.run(10)
C.command("test 19:30 snow moderate")
C.run(5)
C.command("test 19:30 snow heavy")
C.run(37)
C.command("test 19:30 clear")
local s=A.runtime.sim
assert(s.snow>.8 and s.frost>.4 and s.ice>.1 and s.icicle>0)
C.run(15)
assert(s.snow>.1 and s.melt>0 and s.thawFilm>0 and driver:visibleRegionCount()>0)
local saved=A.saveWeatherState(s)
C.command("simulation 0")
C.run(3)
assert(s.snow==saved.snow and s.thawFilm==saved.thawFilm)
C.command("simulation 100")
local function dry(world)
    for _,field in ipairs({"snow","frost","ice","icicle","melt","thawFilm","wet"}) do
        assert(world[field]==0,field.." remained at "..world[field])
    end
    assert(not world.coverSeed and not world.icicleHold and not world.iceplateStage)
end
C.run(35)
dry(s)
assert(driver:visibleRegionCount()==0 and driver.nextDue==math.huge)
C.command("speed 100")
C.run(3)
assert(driver:visibleRegionCount()==0)

-- Warm catch-up must account for the dry time after the last source ran out.
-- A hidden icicle must not reappear when its class is enabled again.
A.setProfileClassEnabled("icicle",false)
local resumed=A.restoreWeatherState(saved,6257)
A.advanceWeather(resumed,1170,"clear",nil,1,55,false,20)
dry(resumed)
A.setProfileClassEnabled("icicle",true)
driver:update(resumed,GetTime()+1,0,true,1)
assert(driver:visibleRegionCount()==0)

-- The thin tail must not depend on sampling frequency or dump all remaining
-- snow into runoff at once.
local function thin(step)
    local world=A.newWeatherState(17)
    world.snow,world.surfaceC=.13,20
    for _=1,10/step do A.advanceWeather(world,1170,"clear",nil,1,step,false,20) end
    return world.snow
end
assert(thin(10)>0 and math.abs(thin(10)-thin(.125))<1e-8)
print("Clear preview and catch-up retire snow, frost, ice, icicles and water completely.")
