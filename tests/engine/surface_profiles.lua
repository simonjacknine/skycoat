-- Profile selection is independent of the model, clocks and class switches.
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local driver=A.profileRenderer
local function panel(key,tier)
    local view=assert(driver:boundPlayback(key),key)
    assert(view.tier==tier and A.profileEffectTier(key)==tier,key.." unexpected tier")
    assert(not view.frame.mouse and not view.frame.wheel)
    return view
end
local function interior(key,tier)
    local view=panel(key,tier)
    local shown=0
    for _,row in ipairs(view.pool) do
        if row.shown and row.path and row.path:find("Immersive",1,true) then shown=shown+1 end
    end
    assert((shown>0)==(tier==3),key.." unexpected interior layer count "..shown)
end

C.command("effect immersive")
C.command("test night snow heavy")
C.command("temperature cold")
C.run(16,30)
interior("player",3)
interior("target",3)
interior("minimap",3)
assert(not SkycoatDB.surfaceProfiles and not SkycoatDB.actionBarProfile)
assert(A.surfaceProfile("player")==0 and A.actionBarProfile()==0)
local model=A.runtime.sim
local loop=panel("player",3).classes.snowfall[1].repeatGroup
local starts=loop.starts
local calls=C.observeProfiles(A)
A.setSurfaceProfile("target",1)
C.run(.4,30)
calls.stop()
assert(calls.resolutions==1 and loop.starts==starts,"one tier change restarted unrelated frames")
assert(A.runtime.sim==model and SkycoatDB.effekt==3 and A.runtime.manual.level==3)
interior("player",3)
interior("target",1)
A.setSurfaceEffectEnabled("target","snowfall",false)
A.setSurfaceProfile("minimap",2)
C.run(.4,30)
interior("minimap",2)
panel("minimapHeader",3)
-- A local preset matching today's default is still an explicit override.
calls=C.observeProfiles(A)
A.setSurfaceProfile("player",3)
A.setSurfaceProfile("player",3)
C.run(.3,30)
calls.stop()
assert(calls.resolutions==0)
C.command("effect subtle")
C.run(.4,30)
interior("player",3)
interior("target",1)
interior("minimap",2)
panel("minimapHeader",1)
assert(SkycoatDB.effekt==1 and A.profileEffectTier()==1 and A.runtime.sim==model)
C.command("simulation 0")
C.command("speed 0")
C.run(.2,30)
local snow=model.snow
A.setSurfaceProfile("target",3)
C.run(.4,30)
interior("target",3)
assert(model.snow==snow and not A.surfaceEffectEnabled("target","snowfall"))
for _,row in ipairs(panel("target",3).classes.snowfall) do assert(not row.shown) end

-- Preserve the exact ID across hidden targets and a change of provider.
TargetFrame:SetShown(false)
C.event("PLAYER_TARGET_CHANGED")
C.run(.4,30)
assert(not driver:isBound("target"))
A.setSurfaceProfile("target",2)
A.setActionBarProfile(3)
C.event("PLAYER_LOGOUT")
local saved=SkycoatDB
assert(saved.surfaceProfiles.target==2 and saved.actionBarProfile==3)
C,A=dofile("tests/fixtures/bbf_fixture.lua")(true,{saved=saved,reload=true,
    beforeLoad=function(_,layout) layout("sheet") end})
driver=A.profileRenderer
C.command("test day rain heavy")
C.run(1,30)
assert(driver:boundIntegration("target")=="BetterBlizzFrames")
panel("target",2)
panel("player",3)
assert(A.profileEffectTier("actionbar6")==3 and A.profileEffectTier("xp")==1)
A.setSurfaceProfile("target",0)
C.run(.4,30)
panel("target",1)
assert(not SkycoatDB.surfaceProfiles.target and not A.surfaceEffectEnabled("target","snowfall"))
A.resetSurfaceProfiles()
C.run(.4,30)
panel("player",1)
assert(not SkycoatDB.surfaceProfiles and not SkycoatDB.actionBarProfile)
assert(not A.surfaceEffectEnabled("target","snowfall") and SkycoatDB.effekt==1)

-- Invalid or future values cannot leak into layer thresholds.
SkycoatDB.surfaceProfiles={target=2.5,player=4,actionbar2="3"}
SkycoatDB.actionBarProfile=-2
assert(A.profileEffectTier("player")==1 and A.profileEffectTier("target")==1)
assert(A.profileEffectTier("actionbar2")==1)
SkycoatDB.surfaceProfiles=false
A.setSurfaceProfile("target",2)
assert(A.profileEffectTier("target")==2)
A.setSurfaceProfile("target",0)
assert(not SkycoatDB.surfaceProfiles)
print("Surface profiles preserve native and BBF choices, visibility, layering and independent clocks.")

-- Two integration-owned IDs can share one immutable generic layout while
-- using different tiers. Late registration must honor earlier preferences.
local left=C.native(UIParent,"Frame",220,200,240,40)
local right=C.native(UIParent,"Frame",520,200,240,40)
A.setSurfaceProfile("customLeft",3)
local remove=assert(SkycoatWeatherProfiles.RegisterIntegration("TwinPanels",{
    apiVersion=1,kind="generic",resolveSurfaces=function()
        return {
            {id="customLeft",preset="rect_3slice_rounded",getFrame=function() return left end},
            {id="customRight",preset="rect_3slice_rounded",getFrame=function() return right end},
        }
    end,
}))
C.run(.5,30)
local full=panel("customLeft",3).used
local light=panel("customRight",1).used
assert(full>light)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
A.setSurfaceProfile("customLeft",1)
local function report()
    local first=#C.messages+1
    C.command("doctor customLeft")
    return table.concat(C.messages,"\n",first)
end
calls=C.observeProfiles(A)
assert(report():find("Profile Immersive · pending Subtle",1,true))
assert(calls.resolutions==0 and calls.assignments==0)
calls.stop()
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.5,30)
assert(panel("customLeft",1).used==light and panel("customRight",1).used==light)
assert(report():find("Profile Subtle · frame",1,true))
remove()
print("Generic siblings keep independent presets and report deferred tier changes.")
