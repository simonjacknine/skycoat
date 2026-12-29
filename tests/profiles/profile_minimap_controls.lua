local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true)
local driver=A.profileRenderer
local owners=dofile("tests/fixtures/minimap_controls_fixture.lua")(C)
local tracking=MinimapCluster.Tracking
for key,obj in pairs(owners) do
    local host,anchor,_,w,h=A.resolveWeatherProfile(key)
    assert(host==obj and anchor==obj.StateTexture and w==23 and h==obj.h,key)
    assert(A.moduleSettingKey(key)=="minimap")
    obj.visible=false
    assert(not A.resolveWeatherProfile(key) and A.resolveWeatherProfile("minimapHeader"))
    obj.visible=true
    local atlas=anchor.atlas
    anchor.atlas="replacement"
    assert(not A.resolveWeatherProfile(key))
    anchor.atlas=atlas
    assert(driver:bind(key,true))
end
local s=A.newWeatherState(6257)
s.kind,s.surfaceC,s.frost="clear",-12,1
local function check(time,count)
    driver:update(s,time,time,true,1)
    for key in pairs(owners) do assert(driver:visibleRegionCount(key)==count,key.." count") end
end
check(10,2)
s.kind,s.fall,s.snow="snow",1,.7
check(11,4)
A.setProfileClassEnabled("snowfall",false)
check(11.25,3)
A.setProfileClassEnabled("snowfall",true)
check(11.5,4)
s.kind,s.surfaceC,s.fall,s.snow,s.frost="clear",12,0,0,0
check(12,0)
tracking.visible=false
assert(not A.resolveWeatherProfile("minimapTracking") and A.resolveWeatherProfile("minimapCalendar"))
SkycoatDB.minimap=false
for key in pairs(owners) do assert(not A.resolveWeatherProfile(key)) end
