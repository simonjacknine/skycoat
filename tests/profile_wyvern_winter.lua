-- Load the shipped TOCs with the unsuffixed atlas names from Forever.
local C,A,groups=dofile("tests/action_winter_fixture.lua")(6257,false,false)
local driver=A.profileRenderer
local caps=MainActionBar.EndCaps
local function artwork(side,figure,file)
    C.setActionCap(side,figure,file)
    C.run(.3,30)
end
artwork("Left","Wyvern",7948326)
artwork("Right","Wyvern",7948326)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
local panels=C.actionPanels()
local function visible(key,id)
    for _,t in ipairs(panels[key].textures) do
        if t.shown and t.path:find(id,1,true) then return t end
    end
end
for _,side in ipairs({"Left","Right"}) do
    local key,id="actioncap"..side:lower(),"Wyvern"..side
    assert(driver:boundLayout(key)=="UI-HUD-ActionBar-Wyvern-"..side.."-C60",id)
    local host,anchor,profile,w,h=A.resolveWeatherProfile(key)
    assert(host==caps[side.."EndCap"] and anchor==host.Texture and w==154 and h==95)
    assert(visible(key,id.."I01") and visible(key,id.."S02FullV03"))
    assert(visible(key,id.."S01") and visible(key,id.."W02") and visible(key,id.."S04Slide"))
    for _,scale in ipairs({.75,1}) do
        local subtle=A.newProfilePlayback()
        assert(subtle:bind(host,anchor,profile,w*scale,h*scale,nil,1))
        local layer=subtle.classes
        assert(layer.snow and layer.ice and layer.icewind and layer.snowfall)
        assert(not layer.snowdrift and not layer.snowslide)
        assert(#subtle.snowCovers==4 and not subtle.frame.mouse and not subtle.frame.wheel)
        for _,row in ipairs(subtle.snowCovers) do
            assert(row.texture.w==154*scale and row.texture.h==80*scale and row.texture.y==14*scale)
            assert(#row.phases==9 and #row.thaw==9 and row.phases[9]==row.thaw[9])
        end
        subtle:bind(nil)
    end
end
assert(visible("xp","XPS02FullV03") and driver:visibleRegionCount("actionbar")==0)
C.command("module xp off")
C.run(.3,30)
assert(driver:visibleRegionCount("actionbar")==0 and driver:visibleRegionCount("xp")==0)
MainStatusTrackingBarContainer.visible=false
A.weatherProfileChanged("xp")
C.run(.3,30)
assert(visible("actionbar","MainS02FullV03"))
MainStatusTrackingBarContainer.visible=true
A.weatherProfileChanged("xp")
C.command("module xp on")
C.run(.3,30)
assert(visible("xp","XPS02FullV03") and driver:visibleRegionCount("actionbar")==0)

local s=A.newWeatherState(6257)
s.kind,s.surfaceC,s.snow,s.coverSeed="wind",-10,1,6257
local now=GetTime()+10
local function draw(rate)
    now=now+.25
    driver:update(s,now,now,true,rate or 1)
end
local function slide(side,suffix)
    local t=assert(visible("actioncap"..side:lower(),"Wyvern"..side.."S04Slide"..suffix))
    for _,g in ipairs(groups) do
        if g.texture==t then
            assert(t.path:match("Slide"..suffix.."$") and g.FlipBook.frames==32 and g.looping=="REPEAT")
            return g
        end
    end
    error("missing native slide")
end
local plays={}
for i,suffix in ipairs({"Light","Medium",""}) do
    s.wind=({.25,.55,1})[i]
    draw()
    for _,side in ipairs({"Left","Right"}) do
        local g=slide(side,suffix)
        if i==1 then plays[side]=g.plays end
        assert(g.playing and g.plays==plays[side])
    end
end
-- Steady samples between native callbacks require no Lua texture writes.
local previous,writes=A.countBenchmark,0
A.countBenchmark=function(label,n)
    if label=="Profile texture assignments" or label=="Profile playback updates" then writes=writes+n end
end
for _=1,1200 do draw() end
A.countBenchmark=previous
assert(writes==0 and slide("Left","").plays==plays.Left and slide("Right","").plays==plays.Right)
draw(0)
assert(not slide("Left","").playing and not slide("Right","").playing)
s.wind,s.kind=0,"clear"
draw()
assert(not visible("actioncapleft","Slide") and visible("actioncapright","WyvernRightS02FullV03"))
s.surfaceC,s.snow,s.melt=12,.5,1
draw()
assert(visible("actioncapleft","WyvernLeftR05Thaw") and visible("actioncapright","WyvernRightR05Thaw"))

-- Changing one end cap should not switch or strand the opposite overlay.
artwork("Left","Gryphon",7948328)
assert(visible("actioncapleft","ActionBar/LeftS02") and not visible("actioncapleft","Wyvern"))
assert(visible("actioncapright","WyvernRightS02"))
artwork("Right","Wyvern",12345)
assert(not driver:isBound("actioncapright") and driver:isBound("actioncapleft"))
artwork("Right","Gryphon",7948328)
assert(visible("actioncapright","ActionBar/RightS02") and not visible("actioncapright","Wyvern"))
print("Both Horde C60 end caps use their own winter layers, shared snow and native motion. 1200 stable samples without repaints.")
