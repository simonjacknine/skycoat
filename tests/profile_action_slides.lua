-- Density changes preserve the current draw of each native clock. Only a
-- loop boundary may roll a new rate, and the speed control scales that rate.
local C,A,groups=dofile("tests/action_winter_fixture.lua")(6257)
C.verticalBars(true)
C.command("test night snow heavy")
C.run(.5,60)
local driver,panels=A.profileRenderer,C.actionPanels()
local state=A.newWeatherState(6257)
state.snow,state.surfaceC,state.coverSeed=1,-10,6257
local now=GetTime()+10
local function draw(rate)
    now=now+.25
    driver:update(state,now,now,true,rate or 1)
    assert(driver.nextDue==math.huge,"native slides scheduled a Lua tick")
end
local function slides(panel)
    local result={}
    for _,g in ipairs(groups) do
        local t=g.texture
        if t.owner==panel and t.shown and t.path and t.path:find("Slide",1,true) then
            result[#result+1]=g
        end
    end
    return result
end
assert(not panels.xp and not driver:isBound("xp"),"both horizontal rows cover XP")
local expected={actionbar=0,actionbar2=2,actionbar3=2,actionbar4=2,actionbar5=2,
    actioncapleft=1,actioncapright=1}
local rates={}
local function check(suffix,rate)
    if not suffix then rates={} end
    for key,n in pairs(expected) do
        local active=slides(assert(panels[key],key))
        assert(#active==(suffix and n or 0),key.." wrong number of slides: "..#active)
        for _,g in ipairs(active) do
            assert(g.texture.path:match("Slide"..suffix.."$"),g.texture.path)
            assert(g.looping=="REPEAT" and g.FlipBook)
            assert(g.scripts.OnLoop and not g.scripts.OnUpdate)
            if not rates[g] then
                assert(not rate and g.rate>0)
                rates[g]=g.rate
            end
            if rate==0 then assert(not g.playing)
            else assert(g.playing and g.rate==rates[g]*(rate or 1)) end
        end
    end
end
state.kind="clear"
draw()
check(nil)
state.kind,state.wind="wind",.25
draw()
check("Light")
-- Only the main bar resumes when the XP track is gone.
MainStatusTrackingBarContainer:GetShownBar().isExpBar=false
A.weatherProfileChanged("xp")
C.run(.3,60)
expected.actionbar=2
rates={}
draw()
check("Light")
local left=slides(panels.actionbar4)[1]
local plays,duration=left.plays,left.FlipBook.duration
state.wind=.55
draw()
check("Medium")
state.wind=1
draw()
check("")
assert(left.plays==plays and left.FlipBook.duration==duration)
local writes=0
A.countBenchmark=function(label,n)
    if label=="Profile texture assignments" or label=="Profile playback updates" then writes=writes+n end
end
for _=1,1200 do draw() end
assert(writes==0 and left.plays==plays)
assert(state.snow==1 and state.coverSeed==6257)
draw(0)
check("",0)
state.wind=.55
draw(0)
check("Medium",0)
draw(2)
check("Medium",2)
state.snow,state.wind=.3,1
draw()
check("Light")
state.snow=.15
draw()
check(nil)
state.kind,state.snow,state.wind,state.fall="snow",1,0,1
draw()
check("")
state.kind,state.surfaceC,state.fall,state.melt="clear",12,0,.4
draw()
check("Medium")
state.melt=.9
draw()
check("")
state.surfaceC=-8
draw()
check(nil)
state.surfaceC=12
draw()
A.setProfileClassEnabled("snowslide",false)
check(nil)
A.setProfileClassEnabled("snowslide",true)
draw()
check("")
A.setProfileClassEnabled("snow",false)
check(nil)

-- Check the actual strip rectangles, including the asymmetric stock
-- frame margins. The bar button area cannot be reached even at full alpha.
local boxes={
    actionbar={{0,1.5,5.5,54.5},{568.5,1.5,3.5,54.5}},
    actionbar2={{-5,-8,5,53},{562,-8,5,53}},
    actionbar3={{-5,-8,5,53},{562,-8,5,53}},
    actionbar4={{-2,-8,2,570},{45,-8,4,570}},
    actionbar5={{-4,-8,4,570},{45,-8,2,570}},
}
for key,edges in pairs(boxes) do
    local h,a,p,w,height=A.resolveWeatherProfile(key)
    for _,scale in ipairs({.75,1}) do
        local view=A.newProfilePlayback()
        assert(view:bind(h,a,p,w*scale,height*scale,nil,1))
        assert(not view.classes.snowslide)
        assert(view:bind(h,a,p,w*scale,height*scale,nil,2))
        assert(not view.frame.mouse and not view.frame.wheel)
        for i,edge in ipairs(edges) do
            local t=view.classes.snowslide[i].texture
            assert(t.point=="TOPLEFT" and t.relative=="TOPLEFT")
            assert(t.x==edge[1]*scale and t.y==-edge[2]*scale and t.w==edge[3]*scale and t.h==edge[4]*scale,key)
        end
    end
end
print("Snow slides: native main/grid/vertical sides and gryphons, 1200 stable updates without repaints.")
