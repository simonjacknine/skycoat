local function close(actual, expected, label)
    assert(math.abs(actual-expected)<1e-6,
        ("%s: %.8f seconds, expected %.8f"):format(label, actual, expected))
end

for _, simulation in ipairs({0,50,100,200}) do
    for _, effect in ipairs({0,100,300}) do
        SkycoatSurface=nil
        SkycoatDB={simulationSpeed=simulation,effectSpeed=effect,effectSetupComplete=true}
        local C=dofile("tests/client.lua")
        C.weather={type=1}
        local A=C.load()
        dofile("tests/material_profile_fixture.lua")(A)
        local R=A.runtime
        for _,mode in ipairs({"live","test day rain heavy"}) do
            C.command(mode)
            local state=mode=="live" and R.real or R.sim
            local age,clock=state.age,A.effectClock(C.clock)
            for i=1,80 do C.advance(.05); C.event("WEATHER_CHANGED") end
            close(state.age-age,4*simulation/100,mode.." simulation")
            close(A.effectClock(C.clock)-clock,4*effect/100,mode.." playback")
        end
    end
end

SkycoatDB={effectSetupComplete=true}
SkycoatSurface=nil
local C=dofile("tests/client.lua")
C.weather={type=2}
local A=C.load()
dofile("tests/material_profile_fixture.lua")(A)
C.command("test night snow heavy")
C.run(2,20)
local R=A.runtime
local preview=R.sim
local played,scene,model=R.play,R.scenePlay,R.modelPlay
C.command("off")
C.run(2,20)
close(A.effectClock(C.clock),played,"disabled preview playback")
C.command("on")
close(R.scenePlay,scene,"preview scene on wake")
close(R.modelPlay,model,"preview material on wake")
C.run(1,20)
C.event("WEATHER_CHANGED")
assert(R.sim==preview and R.real~=R.sim)
C.event("PLAYER_LOGOUT")
assert(SkycoatSurface.world.seed==R.real.seed)
assert(SkycoatSurface.world.age>preview.age,"live weather must include the disabled interval")
print("Live and preview material, playback rates, suspension and character storage verified.")
