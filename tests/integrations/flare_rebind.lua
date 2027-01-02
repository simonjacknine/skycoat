-- A native detached bar can already be visible when FlareUI loads in combat.
-- Exercise discovery and the playback pool without client LoadWith assistance.
local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(1729,true,false,function(c)
    c.installed.Skycoat_FlareUI,c.installed.FlareUI,c.skipLoadWith=true,true,true
    -- The stock Forever ring must also be eligible after /scflare stop.
    for _,region in ipairs({MinimapCluster.MinimapContainer,MinimapBackdrop,
        MinimapCompassTexture,MinimapCompassTextureUnderlay}) do
        region.w,region.h=253,253
    end
    local atlas=C_Texture.GetAtlasInfo
    function C_Texture.GetAtlasInfo(name)
        if name:lower()=="ui-hud-minimap-frame" then return {width=253,height=253} end
        return atlas(name)
    end
    SkycoatDB.effectSetupComplete=true
    SkycoatDB.effekt,SkycoatDB.minimap=3,true
end)
local metadata=C_AddOns.GetAddOnMetadata
function C_AddOns.GetAddOnMetadata(id,key)
    if id=="FlareUI" and key=="Version" then return "7.4.12" end
    return metadata(id,key)
end
function GetBuildInfo() return "1.60.1","71346","",16001 end
local driver=A.profileRenderer
assert(not SlashCmdList.SKYCOATFLARE and not C.loadRequests.Skycoat_FlareUI)
local function settle() C.run(.75,30) end
settle()
local key="actionbar2"
local view=assert(driver:boundPlayback(key))
local panel=view.frame
assert(view.detached and panel:GetParent()==UIParent)
local square=true
local holder=C.native(UIParent,"Frame",500,170,562,45)
holder.grid=C.native(holder,"Frame",500,170,562,45)
local box=C.native(holder.grid,"Frame",500,170,562,45)
holder.grid.box=box
box.strata,box.level="MEDIUM",12
holder.layoutSettings={alwaysShow=true}
FlareUI={db={profile={minimap={enabled=true}}},
    Minimap={initialized=true,Frame=C.native(MinimapCluster,"Frame",250,250,248,247),
        IsSquare=function() return square end,SquareBorder=function() return {line=1.5} end},
    OwnBars={swapped=true,Holder=function(k) if k=="bar2" then return holder end end,
        Cap=function() end,GridSize=function() return 562,45,12,2,12 end,
        FillCorner=function() return "BOTTOMLEFT" end,
        SlotOffset=function(_,i) return "BOTTOMLEFT",(i-1)*47,0 end}}
local function active()
    settle()
    A.integrationDiagnostics(function() end,function(reason) error(reason) end)
    assert(driver:boundIntegration(key)=="FlareUI")
    assert(driver:boundPlayback(key).frame==panel and panel:GetParent()==box)
    assert(panel:GetFrameStrata()==box.strata and panel:GetFrameLevel()==box.level+(view.unitFace and 2 or 1))
    assert(panel:GetAlpha()==1 and panel.scale==1 and panel.ignoreInLayout)
    assert(driver:boundLayout("minimap")==(square and "FlareUI-Square" or "UI-HUD-Minimap-Frame"))
end
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.event("ADDON_LOADED","FlareUI")
settle()
assert(not C.loadRequests.Skycoat_FlareUI and panel:GetParent()==UIParent)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
assert(C.loadRequests.Skycoat_FlareUI==1)
local command=assert(SlashCmdList.SKYCOATFLARE)
active()
square=false
C.command("simulation 200")
C.command("test 19:30 rain moderate")
C.command("test 19:30 snow moderate")
C.command("test 19:30 snow heavy")
C.event("PLAYER_ENTERING_WORLD",false,false)
active()
local weather=dofile("tests/helpers/weather_visibility.lua")
local function checkSnow()
    C.run(10,30)
    assert(weather.visible(A,"minimap","snow"),"round map snow missing")
    assert(weather.visible(A,key,"snow"),"bar 2 snow missing")
end
checkSnow()
-- Report a deferred failure and retry on the next safe world entry.
local api=SkycoatWeatherProfiles
local badBox=C.native(holder.grid,"Frame",500,170,562,45)
function badBox:GetFrameLevel() error("simulated host failure") end
holder.grid.box=badBox
api.Invalidate(key)
settle()
local status,reason=api.GetIntegrationState("FlareUI")
assert(status=="FAILED" and reason:find("simulated host failure",1,true),reason or status)
command("status")
local message=C.messages[#C.messages]
assert(message:find("failed",1,true) and message:find("bind actionbar2",1,true),message)
assert(not driver:boundIntegration("minimap"))
holder.grid.box=box
C.event("PLAYER_ENTERING_WORLD",false,false)
active()
assert(api.GetIntegrationState("FlareUI")=="ACTIVE")
assert(api.GetIntegrationState("NoSuchIntegration")=="STOPPED")
assert(not api.GetIntegrationState(nil))

-- FlareUI can reuse the main metal frame on every bar. Snapshot the
-- contour independently, including its seed, without enabling it natively.
for _,orientation in ipairs({"Horizontal","Vertical"}) do
    local layout="UI-HUD-ActionBar-Frame-"..orientation
    local native=assert(A.profileForLayout("actionbar",layout))
    assert(not A.profileForLayout(key,layout))
    local salt=native.snowCoverSalt
    local external=assert(driver:boundSurface(key).lookup(layout))
    assert(external~=native and external.layers~=native.layers)
    assert(external.snowCoverSalt==A.moduleSalts[key] and native.snowCoverSalt==salt)
end
command("stop")
C.event("PLAYER_ENTERING_WORLD",false,false)
settle()
assert(api.GetIntegrationState("FlareUI")=="STOPPED")
assert(driver:boundPlayback(key).detached and panel:GetParent()==UIParent)
checkSnow()
