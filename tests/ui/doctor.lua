-- Only cached state and package metadata are safe to inspect during combat.
local function report(c,key)
    local first=#c.messages+1
    c.command("doctor"..(key and " "..key or ""))
    return table.concat(c.messages,"\n",first)
end
local function expect(text,part)
    assert(text:find(part,1,true),"missing "..part.." in\n"..text)
end
local C,A,groups,stats=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
C.weather={type=Enum.WeatherType.Rain,intensity=.375}
C.event("WEATHER_CHANGED")
C.run(3)
local reads,weather=stats.reads,C.reads
local text=report(C)
expect(text,"Skycoat diagnostics")
expect(text,"Palettes REGISTERED")
expect(text,"Live · Rain · 38%")
expect(text,"player · native")
expect(text,"target · native")
expect(text,"minimapHeader · native")
expect(text,"FlareUI · ABSENT · integration IDLE")
assert(not C.addons.Skycoat_FlareUI)
expect(text,"Errors 0")
assert(not next(C.loadRequests) and not A.preview and stats.reads==reads and C.reads==weather)

-- A loaded provider and a shown region do not prove that the client
-- accepted a texture. Inspect existing artwork only, never load a probe.
local view=A.profileRenderer:boundPlayback("player")
local probe
for _,row in ipairs(view.classes.rain) do
    if row.shown then probe=row.texture; break end
end
assert(probe)
local readsDuringCombat=0
function probe:GetTexture()
    return self.assignment
end
function probe:IsObjectLoaded() return self.loaded end
function probe:GetAlpha() return 1 end
probe.loaded=false
local snapshot=C.observeProfiles(A)
expect(report(C,"player"),"1 not loaded")
probe.loaded=true
text=report(C,"player")
expect(text,"1 unassigned")
expect(text,"Install the full Skycoat package")
expect(text,"Errors 1")
probe.assignment=probe.sourcePath
text=report(C,"player")
expect(text,"Textures · 1 assigned")
expect(text,"Errors 0")
assert(snapshot.resolutions==0 and snapshot.assignments==0 and snapshot.updates==0)
function probe:GetTexture() error("restricted") end
expect(report(C,"player"),"Errors 0")
function probe:GetTexture() readsDuringCombat=readsDuringCombat+1 end
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
report(C,"player")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
assert(readsDuringCombat==0)
snapshot.stop()
probe.GetTexture,probe.GetAlpha,probe.IsObjectLoaded=nil,nil,nil

C.command("test day sandstorm heavy")
C.run(.75,20)
expect(report(C,"target"),"Falling sand BLOCKED (sand not exposed or too thin)")
C.run(40,20)
local auras=TargetFrame.TargetFrameContent.TargetFrameContentContextual.Auras
local function target(reason)
    C.run(.3,20)
    local before=C.observeProfiles(A)
    local n,t=stats.reads,C.reads
    local output=report(C,"TARGET")
    before.stop()
    assert(stats.reads==n and C.reads==t and before.resolutions==0 and before.assignments==0 and before.updates==0)
    expect(output,"Manual test · Sandstorm · 100%")
    expect(output,"Airborne sand PLAYING")
    expect(output,"Settled sand VISIBLE")
    if reason then expect(output,"Falling sand BLOCKED ("..reason..")")
    else assert(not output:find("Falling sand BLOCKED",1,true)) end
    assert(not output:find("player ·",1,true))
end
auras:SetSize(87,18)
target("auras")
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
auras:SetSize(1,1)
TargetFrame.spellbar.forbidden=true
TargetFrame.spellbar:SetShown(true)
target("restricted lower edge")
TargetFrame.spellbar.forbidden=false
TargetFrame.spellbar:SetShown(false)
TargetFrame.spellbar:SetShown(true)
target("cast bar")
TargetFrame.spellbar:SetShown(false)
TargetFrame.totFrame:SetShown(true)
target("target of target")
TargetFrame.totFrame:SetShown(false)
target()
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.command("speed 0")
text=report(C,"target")
expect(text,"Airborne sand OFF (motion 0%)")
expect(text,"fog PAUSED")
C.command("speed 100")
C.command("motion reduced")
expect(report(C,"target"),"Airborne sand OFF (reduced motion)")
C.command("module target off")
expect(report(C,"target"),"target · DISABLED")
expect(report(C,"missing"),"Unknown surface")
C.command("help")
expect(table.concat(C.messages),"/skycoat doctor")

local bbf=dofile("tests/fixtures/bbf_fixture.lua")
local folder="Skycoat_BetterBlizzFrames"
local options={beforeLoad=function(c,apply)
    apply("sheet")
    local metadata=C_AddOns.GetAddOnMetadata
    function C_AddOns.GetAddOnMetadata(id,key)
        if id=="BetterBlizzFrames" and key=="Version" then return "2.2.6" end
        return metadata(id,key)
    end
end}
C,A=bbf(true,options)
C.run(1,20)
text=report(C)
expect(text,"BetterBlizzFrames 2.2.6 · LOADED · integration ACTIVE")
expect(text,"target · BetterBlizzFrames")
assert(C.loadRequests[folder]==1 and not A.preview)
A.integrationFailed(A.profileRenderer:boundSurface("target"),"test","callback error")
text=report(C)
expect(text,"integration FAILED")
expect(text,"Errors 1")
options.disabled=true
C,A=bbf(true,options)
expect(report(C),"integration DISABLED")
assert(not C.loadRequests[folder])
options.disabled=nil
options.beforeLogin=function()
    function C_AddOns.LoadAddOn() return nil,"DEP_MISSING" end
end
C,A=bbf(true,options)
text=report(C)
expect(text,"integration FAILED")
expect(text,"DEP_MISSING")
expect(text,"Errors 1")
assert(not C.addons[folder])
C=dofile("tests/client.lua")
C.load()
expect(report(C),"Palettes UNAVAILABLE")
assert(not next(C.loadRequests))
C,A=bbf(true,{beforeLoad=function(c)
    c.installed[folder],c.installed.Skycoat_FlareUI=nil,nil
end})
expect(report(C),"No integration packages detected")
assert(not C.loadRequests[folder])
print("Read-only doctor diagnostics cover host state, missing palettes, weather and target masks.")
