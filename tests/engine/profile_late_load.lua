-- Simulate long first reads with stable weather and no further layout events.
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local media={cold={}}
dofile("tests/fixtures/native_flight_fixture.lua")(nil,media)
local timer
C_Timer={After=function(seconds,callback)
    assert(not timer and seconds>0)
    timer=callback
end}
local function poll(count)
    for i=1,count do
        if not timer then return end
        local update=timer
        timer=nil
        update()
    end
end
local driver,create,view=A.profileRenderer,A.newProfilePlayback
A.newProfilePlayback=function(key)
    view=create(key)
    return view
end
local now=1000
for _,id in ipairs({"snowfall","snow","fog","wind","rain","rainfilm","sand","sandstorm","snowdrift"}) do
    for _,delay in ipairs({79,80,120}) do
        assert(driver:bind("player",true))
        local s=A.newWeatherState(6257)
        s.kind,s.episode,s.pattern,s.surfaceC,s.snow,s.fall,s.wind,s.airWind,s.mist,s.frost,s.coverSeed=
            "snow",1,6257,-12,1,1,.6,.62,.16,1,423
        if id=="rain" or id=="rainfilm" then s.kind,s.rain,s.wet="rain",1,1 end
        if id=="sand" or id=="sandstorm" then s.kind,s.dust,s.blow="sand",1,1 end
        media.cold=setmetatable({},{__index=function() return true end})
        now=now+1
        driver:update(s,now,now,true,1)
        local lane
        for _,r in ipairs(view.classes[id]) do if r.loadChecks then lane=r;break end end
        assert(lane,id)
        local file=(lane.dune or lane.mix or lane).texture.path
        media.cold={[file]=true}
        poll(delay)
        media.cold={}
        poll(10)
        assert(lane.shown and lane.texture.shown,id.." stuck after "..delay)
        if id=="snowdrift" and delay>=80 then assert(lane.texture.path~=file) end
        driver:unbind("player")
        poll(1)
        assert(not timer and not lane.shown)
    end
end

-- While a slow file is waiting, a new one still gets its own countdown.
-- Neither an early replacement nor a rebind may publish a retired slot.
local textures=A.profileTextures
local slow={path="first"}
local fresh={path="second"}
local handler={
    ready=function(slot) return slot.ready end,
    retry=function() return true end,
    publish=function(slot) slot.published=slot.path end,
    expired=function(slot) slot.expired=true end,
}
assert(textures.wait(slow,handler))
poll(120)
assert(slow.loadDelay==4 and not slow.expired)
assert(textures.wait(fresh,handler))
poll(1)
assert(slow.loadChecks==122 and fresh.loadChecks==2)
poll(3)
assert(slow.loadChecks==122 and fresh.loadChecks==5)
textures.cancel(slow)
slow.path,slow.ready="new layout",true
assert(not textures.wait(slow,handler))
fresh.ready=true
poll(1)
assert(not slow.published and fresh.published=="second" and not timer)
