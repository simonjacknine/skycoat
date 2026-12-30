-- Use the shipped TOCs unchanged. Even executing a single optional source
-- file would violate the native-only startup contract.
local original=loadfile
function loadfile(path,...)
    assert(not path:find("BetterBlizzFrames",1,true) and not path:find("/BBF",1,true),path)
    return original(path,...)
end
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(863,true,true)
loadfile=original
assert(not A.bbf and not C.addons.Skycoat_BetterBlizzFrames and not C.addonQueries.BetterBlizzFrames)
C.command("test night snow heavy")
C.run(1)
local driver=A.profileRenderer
for _,key in ipairs({"player","target","minimap","minimapHeader"}) do
    assert(driver:isBound(key) and not driver:boundIntegration(key),key)
end
C.command("bbf")
C.command("help")
assert(not table.concat(C.messages," "):find("/skycoat bbf",1,true))

local ready,probes,reports=false,0,0
local api=SkycoatWeatherProfiles
local unregister=assert(api.RegisterIntegration("Later",{
    apiVersion=1,package="Skycoat_Later",
    detect=function() probes=probes+1; return ready end,
    resolveSurfaces=function(ctx)
        assert(ctx.apiVersion==1 and ctx.id=="Later")
        return {{id="target",preset="example",getFrame=function() return false end}}
    end,
    command="later",help="Inspect the replacement.",
    report=function() reports=reports+1; error("unsupported report") end,
}))
C.command("later")
assert(C.messages[#C.messages]:find("Later is not loaded",1,true))
C.event("ADDON_LOADED","Other")
C.run(.5)
assert(probes==1 and reports==0 and driver:isBound("target"))
ready=true
C.event("ADDON_LOADED","Later")
C.run(.5)
assert(probes==2 and not driver:isBound("target") and driver:isBound("player"))
C.event("ADDON_ACTION_BLOCKED","Skycoat_Later","SetPoint")
C.command("status")
local report=table.concat(C.messages,"\n")
assert(report:find("target · idle · Later · unavailable frame",1,true))
assert(report:find("Skycoat_Later SetPoint",1,true))
C.command("later")
C.run(.5)
assert(reports==1 and driver:isBound("target"))
C.command("later")
assert(reports==1)
unregister()
print("Optional runtime absence, late detection, diagnostics and command isolation passed.")
