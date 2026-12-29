-- Load the real sibling through the mock WoW API, never through a test shim.
local folder="Skycoat_Preview"
local function client()
    SkycoatDB={effectSetupComplete=true}
    local C=dofile("tests/client.lua")
    C.weather={type=2,intensity=.9}
    local A=C.load()
    dofile("tests/fixtures/material_profile_fixture.lua")(A)
    return C,A,A.runtime
end
local function unloaded(C,A,R)
    assert(not C.addons[folder] and not C.loadRequests[folder] and not C.addonQueries[folder])
    assert(not A.preview and R.mode=="live" and not R.sim)
end
local C,A,R=client()
local live=R.real
for _,command in ipairs({"live","status","climate","options","seed 3007","simulation 50",
        "speed 120","test noon bogus","test dusk snow 130%","climate Missing Zone","weather nonsense"}) do
    C.command(command)
end
C.run(2)
unloaded(C,A,R)
assert(live.fall>0 and A.sun(720,true)==1 and A.smooth(.5)==.5)
assert(not A.period and not A.demoScene and not A.thawScene)
C.command("demo")
assert(R.mode=="demo" and R.sim.seed==3007 and R.sim~=live)
local info=assert(C.manifests[folder])
assert(info.LoadOnDemand=="1" and info.Dependencies=="Skycoat" and not info.LoadWith)
assert(C.addons[folder]~=A and C.loaded[folder] and A.preview)
for _,mode in ipairs({"extended","loop","edges","forge","thaw","climate-tour","sandstorm","material","demo"}) do
    C.command(mode)
    assert((A.modeCommands[R.mode] or R.mode)==mode and R.sim.kind)
    C.run(.2)
    C.command("status")
    C.command("live")
    assert(R.real==live and R.mode=="live")
end
assert(C.loadRequests[folder]==1,"preview was loaded more than once")

-- The manual controls are independent entry points, including climate probes.
for _,command in ipairs({"test day rain heavy","weather rain","intensity 40%","time 08:15",
        "climate Dun Morogh","temperature cold","humidity 75%"}) do
    C,A,R=client()
    C.command(command)
    assert(C.loadRequests[folder]==1 and R.mode=="test" and R.sim~=R.real,command)
end

-- Failed loads cannot change the active weather or leave a pending retry.
C,A,R=client()
live=R.real
C.disabled[folder]=true
C.command("test night snow heavy")
assert(R.mode=="live" and R.real==live and not R.sim and not A.preview)
assert(C.messages[#C.messages]:find(folder,1,true))
C.disabled[folder]=false
local load=C_AddOns.LoadAddOn
for _,broken in ipairs({
    function() return false,"MISSING" end,
    function() error("client error") end,
    function() return true end,
}) do
    C_AddOns.LoadAddOn=broken
    C.command("demo")
    assert(R.mode=="live" and R.real==live and not R.sim and not A.preview)
    assert(C.messages[#C.messages]:find(folder,1,true))
end
C_AddOns.LoadAddOn=load
C.run(1)
assert(live.fall>0 and C.loadRequests[folder]==1)
C.command("thaw")
assert(R.mode=="schmelze" and C.loadRequests[folder]==2)

-- Defer only the first load. The latest valid request wins and live cancels.
C,A,R=client()
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.command("demo")
C.command("live")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
unloaded(C,A,R)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.command("forge")
C.command("test night snow heavy")
C.command("status")
unloaded(C,A,R)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
assert(R.mode=="test" and R.sim.kind=="snow" and R.manual.level==3)
assert(C.loadRequests[folder]==1)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.command("demo")
assert(R.mode=="demo" and C.loadRequests[folder]==1)

-- Re-entering the world after combat still drains the pending request once.
C,A,R=client()
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.command("sandstorm")
C.event("PLAYER_LEAVING_WORLD")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
unloaded(C,A,R)
C.event("PLAYER_ENTERING_WORLD")
C.event("PLAYER_REGEN_ENABLED")
assert(R.mode=="sandsturm" and C.loadRequests[folder]==1)

-- Older clients can still provide the global loader. A missing loader or
-- mismatched provider must not install a partial preview.
C,A,R=client()
assert(not SkycoatWeatherProfiles.RegisterPreview(folder,1,{}))
local modern=C_AddOns.LoadAddOn
C_AddOns.LoadAddOn=nil
C.command("demo")
unloaded(C,A,R)
LoadAddOn=modern
C.command("demo")
assert(R.mode=="demo" and C.loadRequests[folder]==1)
LoadAddOn=nil
local registered=A.preview
assert(not SkycoatWeatherProfiles.RegisterPreview(folder,1,{}))
assert(A.preview==registered)

-- A third party may have already requested the module before our first use.
C,A,R=client()
C.loadAddon(folder)
assert(R.mode=="live" and not R.sim)
C.command("loop")
assert(R.mode=="loop" and R.sim.rain>0 and not C.loadRequests[folder])
print("Preview loading, live isolation, failure recovery and deferred commands verified.")
