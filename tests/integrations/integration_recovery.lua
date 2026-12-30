-- A host can finish before the core or the palette provider. Exercise
-- the real on-demand package with no client-side LoadWith assistance.
local fixture=dofile("tests/fixtures/bbf_fixture.lua")
local host,folder="BetterBlizzFrames","Skycoat_BetterBlizzFrames"
local function open(early,options)
    options=options or {}
    options.beforeLoad=function(c,layout)
        c.skipLoadWith=true
        c.installed[host]=true
        layout("sheet")
        local rim=PlayerFrame.PlayerFrameContainer.FrameTexture
        rim.bbfPixelRounded=true
        rim.w=198.25
    end
    return fixture(early,options)
end
local function active(c,a)
    local driver=a.profileRenderer
    c.command("test night snow heavy")
    c.run(2,60)
    for _,key in ipairs({"player","target"}) do
        assert(driver:boundIntegration(key)==host,key.." lost the loaded host")
        assert(driver:visibleRegionCount(key)>0,key.." has no weather")
    end
    c.command("bbf")
    assert(c.messages[#c.messages]:find("BBF target",1,true))
    c.event("ADDON_LOADED",host)
    c.event("PLAYER_ENTERING_WORLD",false,false)
    c.run(.5,60)
    assert(c.loadRequests[folder]==1,"duplicate adapter request")
end

local C,A=open(true,{beforeLogin=function(c) c.loadAddon("Skycoat_Palettes") end})
assert(C.addons[folder],"host already loaded at login but its integration never started")
active(C,A)

-- Recheck a host that reported loadedOrLoading=true and loaded=false
-- at registration. Its only ADDON_LOADED may already have fired.
local waiting=true
C,A=fixture(true,{beforeLoad=function(c,layout)
    layout("sheet")
    local query=C_AddOns.IsAddOnLoaded
    function C_AddOns.IsAddOnLoaded(name)
        if name==host and waiting then return true,false end
        return query(name)
    end
end,beforeLogin=function(c)
    c.loadAddon(folder)
    waiting=false
end})
C.run(.75,60)
assert(A.profileRenderer:boundIntegration("target")==host,"lost an in-flight host on login")
assert(not C.loadRequests[folder],"the sibling already registered")

-- A broken sibling declaration must not prevent the rest of the login
-- handlers from publishing their layouts. Never enumerate on zone changes.
local scans=0
C,A=open(true,{beforeLogin=function(c)
    c.installed.Skycoat_Broken=true
    local metadata,count=C_AddOns.GetAddOnMetadata,C_AddOns.GetNumAddOns
    function C_AddOns.GetNumAddOns()
        scans=scans+1
        return count()
    end
    function C_AddOns.GetAddOnMetadata(name,key)
        if name=="Skycoat_Broken" then error("unavailable declaration") end
        return metadata(name,key)
    end
end})
active(C,A)
assert(scans==1 and not C.loadRequests.Skycoat_Broken)
C.command("status")
assert(table.concat(C.messages," "):find("Skycoat_Broken",1,true),"unreported metadata failure")

C,A=open(false)
assert(not C.addons[folder] and not C.loadRequests[folder],"the installed host is still inactive")
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.event("ADDON_LOADED",host)
C.run(.5,60)
assert(not C.loadRequests[folder],"attempted a protected load during combat")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
active(C,A)

C,A=open(true,{disabled=true})
assert(not C.addons[folder] and not C.loadRequests[folder],"disabled sibling was requested")
C,A=open(true,{beforeLogin=function()
    local load=C_AddOns.LoadAddOn
    function C_AddOns.LoadAddOn(name)
        if name==folder then return nil,"DEP_MISSING" end
        return load(name)
    end
end})
C.command("status")
local report=table.concat(C.messages," ")
assert(report:find(folder,1,true) and report:find("DEP_MISSING",1,true),"missing package diagnostic")
assert(not C.addons.Skycoat_Preview,"integration recovery loaded the demo")
print("Optional integration recovery, combat, disabled packages and diagnostics passed.")
