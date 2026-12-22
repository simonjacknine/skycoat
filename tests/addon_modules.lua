-- Only a positive loader signal grants an optional module its surfaces.
local calls,metadata={},0
C_AddOns={
    IsAddOnLoaded=function(name)
        calls[name]=(calls[name] or 0)+1
        if name=="Loading" then return true,false end
        if name=="Missing" then error("unknown addon") end
        return name=="Ready"
    end,
    GetAddOnMetadata=function(name)
        if name=="QuestTargets" then metadata=metadata+1; return "1.9.17" end
    end,
}
function IsAddOnLoaded() error("modern API takes priority") end
-- A stale global alone must never trigger activation or a frame probe.
QuestTargetsFrame=setmetatable({},{__index=function() error("read unloaded tracker") end})
local C,A=dofile("tests/player_winter_fixture.lua")(1234,true)
C.run(1)
assert(A.profileRenderer:isBound("player") and A.profileRenderer:isBound("minimap"))
for _,key in ipairs({"next","nextbar","nextpicker"}) do
    assert(not A.weatherTargets[key] and not A.hasWeatherProfile(key))
end
assert(metadata==0 and calls.QuestTargets==1)

local when=SkycoatWeatherProfiles.WhenAddonLoaded
local seen={}
local function record(key)
    return function() seen[#seen+1]=key end
end
when("Ready",record("ready"))
when("Loading",function()
    record("late")()
    when("loading",record("nested"))
end)
local cancel=when("LOADING",record("canceled"))
cancel()
when("Loading",record("palette"))
when("Missing",record("missing"))
assert(table.concat(seen)== "ready")
C.event("ADDON_LOADED","Other")
C.event("ADDON_LOADED","Loading")
C.event("ADDON_LOADED","LOADING")
when("Loading",record("post"))
assert(table.concat(seen,",")=="ready,late,nested,palette,post")
assert(calls.Loading==1 and not calls.LOADING and calls.Missing==1)

-- The same gate also covers older ownership adapters. Removing an adapter
-- before its dependency loads must release its subscription.
local subscribed,removed=0,0
local function legacy(id)
    A.registerUIAdapter({id=id,keys={"player"},addons={"FutureA","FutureB"},inspect=function() end,
        subscribe=function()
            subscribed=subscribed+1
            return function() removed=removed+1 end
        end})
end
legacy("discard")
A.unregisterUIAdapter("discard")
legacy("keep")
assert(not A.hasUnmappedWeatherAdapter("player"))
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.event("ADDON_LOADED","FutureB")
assert(not A.profileRenderer:isBound("player"),"ownership changed during lockdown")
assert(A.profileRenderer:isBound("minimap"),"unrelated surfaces must keep playing")
C.event("ADDON_LOADED","FutureA")
assert(subscribed==1 and A.hasUnmappedWeatherAdapter("player"))
A.unregisterUIAdapter("keep")
assert(removed==1 and not A.hasUnmappedWeatherAdapter("player"))
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.5)
assert(A.profileRenderer:isBound("player"))

-- Late registration must retain a provider that already owns this key.
local override=function() end
A.registerWeatherTarget("nextpicker",override)
QuestTargetsFrame=nil
C.event("ADDON_LOADED","QuestTargets")
assert(A.weatherTargets.nextpicker==override)
A.registerWeatherTarget("nextpicker",nil)
local builtin=A.weatherTargets.nextpicker
C.event("ADDON_LOADED","QuestTargets")
assert(builtin and A.weatherTargets.nextpicker==builtin)
for _,key in ipairs({"next","nextbar","nextpicker"}) do
    assert(A.builtinWeatherTargetActive(key))
end
C.run(1)
assert(calls.QuestTargets==1 and metadata>0 and A.profileRenderer:isBound("player"))
local before=metadata
C.run(3)
assert(metadata==before,"playback polled an addon")
print("Optional addon load order, stock HUD, shared callbacks and adapter ownership passed.")
