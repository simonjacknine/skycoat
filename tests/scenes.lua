local C=dofile("tests/client.lua")
local A=C.load()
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
local function itinerary(seed)
    local order,weather={},{}
    local previous
    for t=0,A.period.demo-1 do
        local chapter=A.demoChapter(t,seed)
        if chapter~=previous then order[#order+1]=chapter; previous=chapter end
        local _,kind=A.demoScene(t,seed)
        weather[kind]=true
    end
    for _,kind in ipairs({"clear","indoors","rain","snow","frost","storm","sand","fog","dew","wind"}) do
        assert(weather[kind],"missing weather in journey: "..kind)
    end
    assert(A.demoChapter(0,seed)==A.demoChapter(A.period.demo,seed))
    return table.concat(order,",")
end
local journey=itinerary(1729)
assert(itinerary(42)~=journey and itinerary(1729)==journey)
local l={}
A.mixLight(l,1170,nil); assert(l.r>l.b*3 and l.dusk==1)
A.mixLight(l,1380,nil); assert(l.b>l.r*2 and l.moon==1)
C.command("schmelze")
C.run(11.9); local s=A.runtime.sim; local peak=s.snow; assert(peak>.4)
C.run(2); assert(s.snow>peak*.80 and s.wet>0)
C.run(6); assert(s.snow>.1 and s.wet>.12 and A.runtime.light.sun>.55 and s.melt>.03)
C.run(24); assert(s.snow==0 and s.wet<.03)
print("Daylight curve, seeded weather journey and 48-second thaw verified.")
