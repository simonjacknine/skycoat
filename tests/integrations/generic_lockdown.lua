local spec=dofile("tests/contracts/Skycoat_GenericTest_fixture.lua")
local C,A,groups,ctx=spec.open("early",{
    saved={effectSetupComplete=true,effekt=3,seed=3007,seedRandom=false,
        player=true,target=false,minimap=false,tracker=false,xp=false,chat=false,actionbar=false},
    beforeLoad=function() end,
})
local driver=A.profileRenderer
C.command("test night snow heavy")
C.run(10,60)
local function active(path,width)
    assert(driver:visibleRegionCount("player")>0)
    for _,group in ipairs(groups) do
        local t=group.texture
        if group.playing and group.FlipBook and t.path==path then
            assert(t.w==width and t.relative=="TOP" and t.y==0)
            assert(#t.masks==1 and t.masks[1].w==ctx.host.w*1.2,"stale atmospheric mask")
            return
        end
    end
    error("missing prepared book for width "..width)
end
local function resize(width,public)
    C.combat=true
    C.event("PLAYER_REGEN_DISABLED")
    local calls=C.observeProfiles(A)
    C.event("UPDATE_SHAPESHIFT_FORM")
    C.run(.25,60)
    assert(driver:visibleRegionCount("player")>0,"unrelated event hid valid weather")
    if type(public)=="string" then
        ctx.host.w=width
        C.event(public)
    elseif public then
        ctx.host.w=width
        SkycoatWeatherProfiles.Invalidate("player")
    else
        ctx.host:SetSize(width,40)
    end
    C.command("module player on")
    C.event("UPDATE_SHAPESHIFT_FORM")
    C.run(1,60)
    assert(calls.resolutions==0 and driver:visibleRegionCount("player")==0,"stale combat overlay")
    C.combat=false
    C.event("PLAYER_REGEN_ENABLED")
    C.run(1,60)
    calls.stop()
    assert(calls.resolutions==1,"expected one safe layout pass")
end
active("Harmony/HeaderS01",152)
resize(420)
active("Harmony/SillS01",504)
resize(240,"UI_SCALE_CHANGED")
active("Tracker/RailS01",288)
resize(120,"DISPLAY_SIZE_CHANGED")
active("Harmony/HeaderS01",152)
resize(420,"EDIT_MODE_LAYOUTS_UPDATED")
active("Harmony/SillS01",504)
resize(1500,true)
assert(not driver:isBound("player"))
ctx.host:SetSize(120,40)
C.run(1,60)
active("Harmony/HeaderS01",152)
