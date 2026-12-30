local C=dofile("tests/client.lua")
local cpu,price=0,0
function debugprofilestop() return cpu end
-- A second clock with another origin must not be mixed into the deadline.
GetTimePreciseSec=function() return 1000 end
C.weather={type=2}
SkycoatDB={effectSetupComplete=true}
local A=C.load()
dofile("tests/fixtures/material_profile_fixture.lua")(A)
C.advance(0)
local advance=A.advanceWeather
local count=0
A.advanceWeather=function(s,m,k,n,g,dt,...)
    if s==A.runtime.real and dt>0 then cpu=cpu+price; count=count+1 end
    return advance(s,m,k,n,g,dt,...)
end
local function backlog(inCombat)
    C.combat=inCombat
    C.event(inCombat and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
    count,price=0,.4
    C.clock=C.clock+24
    C.event("WEATHER_CHANGED")
    assert(A.liveWorkPending())
    return count
end
local outside=backlog(false)
assert(outside==4,"free frame should run four 0.4 ms steps against a 1.5 ms deadline, got "..outside)
local function drain()
    price=.04
    for i=1,25 do
        C.advance(1/60)
        if not A.liveWorkPending() then return end
    end
    error("deferred work never completed")
end
drain()
assert(backlog(true)==2,"combat deadline should stop after 0.8 ms")
drain()
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
drain()
print("Live material work respects the normal and combat frame budgets.")

-- Compare the same running simulation and a single native FlipBook on both
-- player frames. Exclude accumulating materials and their legitimate swaps.
local fixture=dofile("tests/contracts/Skycoat_GenericTest_fixture.lua")
local baseline={}
for _,order in ipairs({"absent","early"}) do
    local saved={effectSetupComplete=true,effekt=2,seed=3007,seedRandom=false,
        player=true,target=false,minimap=false,tracker=false,xp=false,chat=false,actionbar=false}
    local client,addon,groups=fixture.open(order,{saved=saved,beforeLoad=function() end})
    for _,def in ipairs(addon.profileClasses) do
        if def.id~="snowfall" then addon.setProfileClassEnabled(def.id,false) end
    end
    client.command("test night snow heavy")
    client.run(10,60)
    if order=="absent" then fixture.absent(client,addon.profileRenderer)
    else fixture.active(client,addon.profileRenderer,false) end
    local loop
    for _,group in ipairs(groups) do
        if group.playing and group.FlipBook then
            assert(not loop,"expected one snowfall FlipBook")
            loop=group
        end
    end
    assert(loop and loop.texture.shown,"missing active snowfall FlipBook")
    local plays=loop.plays
    for _,frame in ipairs(client.frames) do
        assert(not frame.scripts.OnUpdate or frame.events.WEATHER_CHANGED,"unexpected per-frame callback")
    end

    -- Each client owns fresh mock metatables. Record calls even when the
    -- production adapter catches an error and recovers on the same frame.
    local unexpected
    local function watch(object,methods)
        for _,name in ipairs(methods) do
            local original=object[name]
            if original then
                object[name]=function(...)
                    unexpected=unexpected or name
                    return original(...)
                end
            end
        end
    end
    watch(addon,{"selectGenericProfile","bindGenericClip","releaseGenericClip","maskGenericRow",
        "bindGenericAir","fitGenericAir"})
    watch(addon.profileRenderer,{"bind"})
    watch(getmetatable(UIParent),{"GetRect","GetCenter","GetWidth","GetHeight","GetSize","GetEffectiveScale"})
    watch(getmetatable(loop.texture.owner),{"GetRect","GetCenter","GetPoint","GetNumPoints",
        "SetPoint","SetAllPoints","ClearAllPoints","SetSize","SetClipsChildren"})
    watch(getmetatable(loop.texture),{"SetPoint","SetAllPoints","ClearAllPoints","SetSize","SetTexCoord","SetTexture"})
    for _,hz in ipairs({30,144}) do
        local calls=client.observeProfiles(addon)
        client.run(3,hz)
        calls.stop()
        assert(not unexpected,"steady playback invoked "..tostring(unexpected))
        assert(loop.playing and loop.plays==plays,"steady playback restarted the FlipBook")
        assert(calls.resolutions==0 and calls.assignments==0 and calls.updates==0)
        assert(calls.steps>0 and calls.samples>0,"simulation or sampling went idle")
        if order=="absent" then baseline[hz]=calls
        else
            assert(calls.steps==baseline[hz].steps and calls.samples==baseline[hz].samples,
                "generic playback changed native scheduling at "..hz.." Hz")
        end
    end
end
print("Generic snowfall matches native scheduling at both 30 and 144 Hz without layout or texture work.")
