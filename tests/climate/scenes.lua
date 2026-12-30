local C=dofile("tests/client.lua")
local A=C.load()
dofile("tests/fixtures/material_profile_fixture.lua")(A)
local function close(a,b) return math.abs(a-b)<.00001 end
for minute=0,1439 do
    local a,b,c,d=A.light(minute)
    local x,y,z,q=A.light(minute+.01)
    assert(close(a+b+c+d,1))
    assert(math.max(math.abs(a-x),math.abs(b-y),math.abs(c-z),math.abs(d-q))<.0002)
end
local _,onlyDay=A.light(nil,true)
local _,_,_,onlyMoon=A.light(nil,false)
assert(onlyDay==1 and onlyMoon==1)
local dawn,day,dusk,night=A.light(nil); assert(dawn+day+dusk+night==0)
C.command("demo")
local function itinerary(seed)
    local order,weather={},{}
    local previous
    for t=0,A.preview.period.demo-1 do
        local chapter=A.preview.demoChapter(t,seed)
        if chapter~=previous then order[#order+1]=chapter; previous=chapter end
        local _,kind=A.preview.demoScene(t,seed)
        assert(kind~="dew","climate-only placeholder in demo")
        weather[kind]=true
    end
    for _,kind in ipairs({"clear","indoors","rain","snow","frost","storm","sand","fog","wind"}) do
        assert(weather[kind],"missing weather in journey: "..kind)
    end
    assert(A.preview.demoChapter(0,seed)==A.preview.demoChapter(A.preview.period.demo,seed))
    return table.concat(order,",")
end
local journey=itinerary(1729)
assert(itinerary(42)~=journey and itinerary(1729)==journey)
C.command("schmelze")
C.run(11.9); local s=A.runtime.sim; local peak=s.snow; assert(peak>.4)
C.run(2); assert(s.kind=="clear" and s.snow>peak*.80)
C.run(6); assert(s.snow>.1 and s.melt>.03)
C.run(24); assert(s.snow<peak*.15 and s.melt<.07)
print("Daylight curve, seeded weather journey and 48-second thaw verified.")

-- A recording starts at phase zero. The first cycle must close just like later
-- cycles, for every painted rain channel (including the retained rain film).
C.command("loop")
local loop=A.runtime.sim
local function pose()
    return {loop.rain, loop.wet, loop.wind, loop.mist, loop.airWind}
end
local first=pose()
assert(first[1]>.5 and first[2]>.5,"a freshly selected rain loop needs its authored starting pose")
C.run(2.5,20)
local middle=pose()
assert(close(first[5],.32) and middle[5]==0,"the rain loop should peak at light wind")
for i=1,#first do assert(not close(first[i],middle[i]),"loop channel did not follow its weather phase") end
C.run(2.5,20)
local ending=pose()
for i=1,#first do assert(close(first[i],ending[i]),"rain loop does not close, channel "..i) end
local base="Interface\\AddOns\\Skycoat\\Media\\"
local phases={base.."OverBank1.tga",base.."OverBank2.tga",base.."OverBank3.tga"}
A.registerWeatherProfile("minimap","clock-fixture",{width=215,height=226,layers={{
    class="rain",point="TOP",relativePoint="TOP",x=0,y=0,width=32,height=8,phases=phases,frameSeconds=.4,
}}})
C.command("loop")
C.run(.3,20)
local tile
for _,frame in ipairs(C.frames) do
    for _,texture in ipairs(frame.textures) do
        if texture.shown and texture.path=="OverBank1" then tile=texture end
    end
end
assert(tile,"rain palette did not show its first frame")
C.run(5,20)
assert(tile.shown and tile.path=="OverBank1","the rain animation must return to the same phase on the second capture cycle")

-- The capture boundary can land between both a material tick and a playback
-- tick. It still has to publish the opening pose on the first frame there.
A.registerWeatherProfile("minimap","clock-fixture",{width=215,height=226,layers={{
    class="wind",point="TOP",relativePoint="TOP",x=0,y=0,width=32,height=8,phases=phases,frameSeconds=.1,
}}})
for _,fps in ipairs({59,23}) do
    C.command("loop")
    assert(tile.path=="OverBank1" and tile.shown)
    C.run(5,fps)
    assert(tile.path=="OverBank1" and tile.shown,"loop missed its closing frame at "..fps.." FPS")
end
C.command("speed 0")
C.command("loop")
local still=A.runtime.sim
local opening=still.wet
C.run(5,59)
assert(close(still.wet,opening),"the material pose must close even with animation paused")
