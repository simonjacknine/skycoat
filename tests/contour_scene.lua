local C=dofile("tests/client.lua")
local A=C.load()
C.command("kanten")
assert(A.runtime.mode=="kanten","the contour study must run through the addon command")
local phases={{2,"clear","cold"},{16,"snow","cold"},{36,"clear","mild"},{50,"rain","mild"},{64,"clear","cold"},{80,"clear","mild"}}
for _,row in ipairs(phases) do
    local m,k,n,g,d,thermal=A.contourScene(row[1])
    assert(k==row[2] and thermal==row[3] and A.finite(m) and g>0)
    local _,repeatKind,_,_,_,repeatAir=A.contourScene(row[1]+84)
    assert(repeatKind==k and repeatAir==thermal)
end
C.command("test nacht regen stark"); C.command("temperatur mild"); C.run(9)
local state=A.runtime.sim
assert(state.wet>.12 and state.ice==0)
C.command("wetter klar"); C.command("temperatur kalt"); C.run(14)
assert(A.runtime.sim==state and state.ice>.10 and state.fall==0)
C.command("temperatur mild"); C.run(6)
local _,_,_,_,_,thermal=A.contourScene(0)
assert(state.cold<.5 and thermal=="cold")
C.command("live")
C.weather={type=0}; C.hour=23; C.event("WEATHER_CHANGED"); C.run(8)
assert(A.runtime.real.cold==0 and A.runtime.live.kind=="clear")
C.weather={type=1}; C.event("WEATHER_CHANGED"); C.run(19)
local real=A.runtime.real
assert(real.wet>.02)
C.command("temperatur kalt")
-- The command advances live material to the command timestamp before copying it.
assert(A.runtime.sim~=real and math.abs(A.runtime.sim.wet-real.wet)<.00001,"cooling the live view for a test must copy its existing water")
C.command("wetter klar"); C.run(12)
assert(A.runtime.sim.ice>0 and real.ice==0)
print("Recorded contour cycle and independent cold/mild manual air verified")
