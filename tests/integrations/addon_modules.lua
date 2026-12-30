-- A loaded third-party addon must not opt itself into the stock HUD.
local calls,metadata={},0
C_AddOns={
    IsAddOnLoaded=function(name)
        calls[name]=(calls[name] or 0)+1
        if name=="Loading" then return true,false end
        if name=="Missing" then error("unknown addon") end
        return name=="Ready" or name=="QuestTargets"
    end,
    GetAddOnMetadata=function(name)
        if name=="QuestTargets" then metadata=metadata+1; return "1.9.17" end
    end,
}
function IsAddOnLoaded() error("modern API takes priority") end
QuestTargetsFrame=setmetatable({},{__index=function() error("read external tracker") end})
QuestTargetsTargetPicker,QuestTargetsMaster=QuestTargetsFrame,QuestTargetsFrame
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(1234,true)
C.run(1)
assert(A.profileRenderer:isBound("player") and A.profileRenderer:isBound("minimap"))
local function nativeOnly()
    assert(metadata==0 and not calls.QuestTargets)
    for _,key in ipairs({"next","nextbar","nextpicker"}) do
        assert(not A.weatherTargets[key] and not A.hasWeatherProfile(key))
        assert(not A.moduleNames[key] and not C.settings.variables["SKYCOAT_"..key])
    end
end
nativeOnly()
assert(not next(calls),"native startup must not probe optional addons")
assert(not C.addons.Skycoat_BetterBlizzFrames and SkycoatDB.next==nil and SkycoatDB.nextbar==nil)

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
local weak=setmetatable({},{__mode="v"})
local function queueTransient()
    local state={}
    weak[1]=state
    when("Loading",function() assert(weak[1]==state) end)
end
queueTransient()
when("Missing",record("missing"))
assert(table.concat(seen)== "ready")
C.event("ADDON_LOADED","Other")
C.event("ADDON_LOADED","Loading")
C.event("ADDON_LOADED","LOADING")
when("Loading",record("post"))
assert(table.concat(seen,",")=="ready,late,nested,palette,post")
assert(calls.Loading==1 and not calls.LOADING and calls.Missing==1)

-- A retained cancellation handle must not pin already delivered callbacks.
collectgarbage()
collectgarbage()
assert(not weak[1],"completed callback captures retained")
cancel()

-- Old saved options and late load notifications must have no effect.
SkycoatDB.next,SkycoatDB.nextbar=true,true
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.event("ADDON_LOADED","Unrelated")
C.event("ADDON_LOADED","QuestTargets")
C.run(.5)
nativeOnly()
assert(A.profileRenderer:isBound("player") and A.profileRenderer:isBound("minimap"))
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.event("ADDON_LOADED","QuestTargets")
C.run(3)
C.command("help")
C.command("status")
assert(not table.concat(C.messages," "):find("Next!",1,true))
assert(not table.concat(C.messages," "):find("nextbar",1,true))
nativeOnly()
assert(A.profileRenderer:isBound("player") and A.profileRenderer:isBound("minimap"))

-- A late built-in still defers to the resolver registered by a provider.
local override,builtin=function() end,function() end
A.registerWeatherTarget("example",override)
A.registerBuiltinWeatherTarget("example",builtin)
assert(A.weatherTargets.example==override)
A.registerWeatherTarget("example",nil)
assert(A.weatherTargets.example==builtin)
print("Native HUD, optional loader callbacks and external frame isolation passed.")
