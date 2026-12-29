-- The active UI can change layout without stopping the weather.
local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(6257)
dofile("tests/fixtures/native_flight_fixture.lua")(nil,{cold={}})
local warm={After=function() error("warm fog should not need a timer") end}
local state=A.newWeatherState(6257)
state.kind,state.mist="fog",1
local function finish(group)
    if group.playing then
        group.playing=false
        group.scripts.OnFinished(group)
    end
end
local function check(key,scale,expected)
    local host,anchor,p,w,h,_,side=A.resolveWeatherProfile(key)
    local previous=C_Timer
    C_Timer=warm
    local view=A.newProfilePlayback(key)
    assert(host and view:bind(host,anchor,p,w*scale,h*scale,side,2),key)
    local rows=view.classes.fog
    assert(rows and #rows==#expected,key)
    local function draw(amount)
        assert(not view:setClass("fog",amount,0,false,false,true,.2,false,nil,state))
    end
    draw(.5)
    for i,r in ipairs(rows) do
        assert(r.phases[1]:find("Fog\\"..expected[i].."H02.tga",1,true),key)
        assert(r.mix and r.shown and r.texture.alpha==.5)
        local g=r.repeatGroup
        assert(g.playing and g.FlipBook.frames==128 and g.rate>=.97 and g.rate<=1.03)
        assert(g.scripts.OnLoop and not g.scripts.OnUpdate)
        r.starts=g.starts
    end
    draw(.75)
    for _,r in ipairs(rows) do
        assert(r.mix.group.playing and r.mix.front.duration==.18)
        assert(r.mix.front.start==.5 and r.mix.front.finish==.75)
        finish(r.mix.group)
        assert(r.texture.alpha==.75 and r.repeatGroup.starts==r.starts)
        local g=r.repeatGroup
        g.scripts.OnLoop(g)
        finish(r.mix.group)
        assert(r.shown and r.texture.alpha==.75 and r.repeatGroup.playing)
    end
    draw(0)
    for _,r in ipairs(rows) do assert(not r.shown and not r.repeatGroup.playing) end
    view:bind(nil)
    C_Timer=previous
end

local grids={MultiBarBottomLeft,MultiBarBottomRight,MultiBarRight,MultiBarLeft,MultiBar5,MultiBar6,MultiBar7}
for _,scale in ipairs({1,.75}) do
    check("actionbar",scale,{"Main"})
    for n,bar in ipairs(grids) do
        C.setActionBar(n+1,true)
        local key="actionbar"..(n+1)
        bar.isHorizontal,bar.w,bar.h=true,562,45
        check(key,scale,{"Grid"})
        bar.isHorizontal,bar.w,bar.h=false,45,562
        check(key,scale,{"Head","Flank","Flank"})
    end
end
local grid=grids[1]
grid.numButtonsShowable,grid.numRows=11,4
grid.isHorizontal,grid.w,grid.h=true,139,186
check("actionbar2",1,{"Grid","Grid"})
grid.isHorizontal,grid.w,grid.h=false,186,139
check("actionbar2",1,{"Head","Flank","Flank","Flank"})
for _,figure in ipairs({"Wyvern","Gryphon"}) do
    for _,side in ipairs({"Left","Right"}) do
        C.setActionCap(side,figure,figure=="Gryphon" and 7948328 or 7948326)
        check("actioncap"..side:lower(),1,{(figure=="Wyvern" and "Wyvern" or "")..side})
    end
end
for _,span in ipairs({"Full","Left","Right"}) do
    C.setActionBar(2,span=="Right")
    C.setActionBar(3,span=="Left")
    check("xp",1,{"XP"})
end
print("H02: fitted bars, stepped ledges, sculptures and XP use uninterrupted native fog loops.")
