-- Only the host event can trigger automatic loading. A later unrelated
-- event must not repair a missed startup before the core gets to login.
local fixture=dofile("tests/fixtures/bbf_fixture.lua")
local host,folder="BetterBlizzFrames","Skycoat_BetterBlizzFrames"
local function restored(c,layout)
    layout("sheet")
    local rim=PlayerFrame.PlayerFrameContainer.FrameTexture
    rim.bbfPixelRounded,rim.w=true,198.25
end
local function login(c)
    c.loadAddon("Skycoat_Palettes")
    c.event("ADDON_LOADED","OtherAddon")
    c.event("ADDON_LOADED",host)
    assert(not c.addons[folder],"unrelated events masked a missed automatic load")
end
local function verify(c,a)
    c.command("test night snow heavy")
    c.run(2,60)
    for _,key in ipairs({"player","target"}) do
        assert(a.profileRenderer:boundIntegration(key)==host,key.." lost its preconfigured layout")
        assert(a.profileRenderer:visibleRegionCount(key)>0,key.." lost its weather")
    end
    assert(c.loadRequests[folder]==1,"expected one explicit recovery")
end
local cold,core=fixture(true,{beforeLoad=restored,beforeLogin=login})
verify(cold,core)
local saved=SkycoatDB
local entered
local reloaded,nextCore=fixture(true,{saved=saved,reload=true,beforeLoad=restored,beforeLogin=function(c)
    login(c)
    local f=CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent",function(_,_,initial,reload) entered=not initial and reload end)
end})
assert(entered and reloaded.addons[folder]~=cold.addons[folder] and SkycoatDB==saved)
verify(reloaded,nextCore)

-- A host that arrives between core and login can load the sibling directly.
local automatic,a=fixture(false,{beforeLoad=restored,beforeLogin=function(c)
    c.event("ADDON_LOADED",host)
    assert(c.addons[folder],"missed the host's automatic loading opportunity")
end})
automatic.run(.6,60)
assert(not automatic.loadRequests[folder] and a.profileRenderer:boundIntegration("target")==host)

-- No code should be executed for a package absent from this installation.
local absent,native=fixture(false,{beforeLoad=function(c) c.installed[folder]=nil end})
absent.event("ADDON_LOADED",host)
absent.run(.6,60)
assert(not absent.addons[folder] and not absent.loadRequests[folder] and native.profileRenderer:isBound("target"))
print("Cold login, restored UI, automatic host load and missing package verified.")
