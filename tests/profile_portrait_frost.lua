local C,A,groups,counts=dofile("tests/player_winter_fixture.lua")(6257,false,true)
local driver=A.profileRenderer
local expected={player={"Player",6,-5},target={"Target",127.5,-2.5}}
local panels={}
for key,point in pairs(expected) do
    C.command("module "..key.." on")
    local parent,anchor,profile,w,h=A.resolveWeatherProfile(key)
    assert(parent and anchor and profile,key)
    local names={}
    for seed=1,100 do
        local family=profile.variants[A.profileVariant(profile,key,seed)]
        local layer=family[#family]
        assert(layer.glass and layer.class=="ice")
        names[layer.phases[1]]=true
    end
    local n=0
    for _ in pairs(names) do n=n+1 end
    assert(n==3,"expected three seeded patterns")
    local active=profile.variants[A.profileVariant(profile,key)]
    point[1]=assert(active[#active].phases[1]:match("([^\\]+)Grow1.tga$"))
    local view=A.newProfilePlayback()
    for _,scale in ipairs({.75,1,2}) do
        assert(view:bind(parent,anchor,profile,w*scale,h*scale,nil,1))
        local count=0
        for _,layer in ipairs(view.classes.ice) do
            if layer.phases[1]:find("PortraitFrost",1,true) then
                count=count+1
                local t=layer.texture
                assert(t.x==point[2]*scale and t.y==point[3]*scale and t.w==60*scale and t.h==60*scale)
                assert(#layer.phases==12 and #layer.thaw==12 and layer.phases[12]==layer.thaw[12])
                assert(not layer.loop and not layer.flight)
            end
        end
        assert(count==1,"missing single glass layer on "..key)
        view:bind(nil)
    end
    assert(driver:isBound(key) or driver:bind(key,true))
    for _,g in ipairs(groups) do
        local panel=g.texture.owner
        if panel~=view.frame and panel.parent==parent and panel.anchor==anchor then panels[key]=panel; break end
    end
    assert(panels[key] and not panels[key].mouse and not panels[key].wheel)
end
local s=A.newWeatherState(6257)
local now=1000
local function pose(frost,thaw)
    now=now+.25
    s.kind,s.surfaceC,s.frost,s.melt="clear",thaw and 15 or -12,frost,thaw and .4 or 0
    driver:update(s,now,now,true,1)
    assert(driver.nextDue==math.huge,"portrait frost scheduled an animation tick")
end
local function check(stage)
    for key,panel in pairs(panels) do
        local n=0
        for _,t in ipairs(panel.textures) do
            if t.shown and t.path:find("PortraitFrost/",1,true) then
                n=n+1
                assert(stage and t.path=="PortraitFrost/"..expected[key][1]..stage,t.path)
            end
        end
        assert(n==(stage and 1 or 0),key.." "..tostring(stage))
    end
end
pose(0); check(nil)
pose(.25); check("Grow3")
pose(1); check("Full")
local before,writes,was=counts.reads,0,A.countBenchmark
A.countBenchmark=function(name)
    if name=="Profile playback updates" or name=="Profile texture assignments" then writes=writes+1 end
end
for n=1,1200 do pose(1) end
A.countBenchmark=was
assert(writes==0 and counts.reads==before and counts.scans==0,"stable glass did work")
pose(.5,true); check("Thaw6")
pose(.52); check("Grow7")
pose(0,true); check(nil)
pose(1); check("Full")
A.setProfileClassEnabled("ice",false)
check(nil)
A.setProfileClassEnabled("ice",true)
pose(.75); check("Grow9")
C.unitTargetExists=false
C.event("PLAYER_TARGET_CHANGED")
C.run(.4,30)
assert(not driver:isBound("target") and driver:visibleRegionCount("target")==0)
pose(.5,true)
assert(driver:visibleRegionCount("target")==0)
C.unitTargetExists=true
C.event("PLAYER_TARGET_CHANGED")
C.run(.4,30)
pose(.5,true); check("Thaw6")
print("Portrait glass follows frost, thaw, scaling and the existing ice switch without animation ticks.")
