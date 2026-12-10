local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local state=A.newState(1729)
local original=A.light
local lights=0
A.light=function(...)
    lights=lights+1
    return original(...)
end
local function step(minute,kind,intensity,dt)
    A.advance(state,minute,kind,intensity,1,dt,true,"mild")
end
for i=1,100 do step(744,"clear",1,.05) end
assert(lights==1,"unchanged global inputs recomputed the daylight target")
step(745,"rain",1,.05)
local rain=state.rain
step(745,"rain",3,.05)
assert(lights==2 and state.rain>rain,"rain intensity failed to change independently of daylight")
for i=1,100 do step(745,"rain",3,.05) end
local soaked=state.wet
assert(soaked>0)
step(745,"clear",1,.05)
local drying=state.wet
assert(drying>0 and drying<soaked,"a weather change must start at the present film")
step(745,"rain",3,0)
assert(state.wet==drying,"a second weather change reset the visible film")
for i=1,120 do step(745,"rain",3,.05) end
assert(state.wet>drying and lights==2,"returning rain must build on the existing wet film")
print("Stable daylight targets, independent rain intensity and interrupted wet-film transitions passed.")
