local C,A,groups,fixture=dofile("tests/action_winter_fixture.lua")(6257)
local top="Blizzard-ActionBar-Horizontal"
local main="UI-HUD-ActionBar-Frame-Horizontal"
local xp="UI-HUD-ExperienceBar-Frame"
local caps=MainActionBar.EndCaps
local function bind(key,layout,scale)
    local host,anchor,p,w,h,id,side=A.resolveWeatherProfile(key)
    assert(host and id==layout,key.." needs matching winter artwork")
    local view=A.newProfilePlayback()
    assert(view:bind(host,anchor,p,w*scale,h*scale,side,3))
    assert(#view.snowCovers==4 and not view.frame.mouse and not view.frame.wheel)
    return view
end
local function snow(view,amount,thaw,s)
    view:setClass("snow",amount,0,thaw,false,false,.1,false,nil,s)
    local active=0
    for _,row in ipairs(view.snowCovers) do
        if row.shown then active=active+1; assert(view.activeCover==row) end
    end
    assert(active==(amount>0 and 1 or 0),"one cover per surface")
    return view.activeCover
end
for _,scale in ipairs({.75,1}) do
    local views={bind("actionbar",main,scale),bind("actionbar2",top,scale),bind("actionbar3",top,scale),
        bind("actioncapleft","UI-HUD-ActionBar-Gryphon-Left-C60",scale),
        bind("actioncapright","UI-HUD-ActionBar-Gryphon-Right-C60",scale)}
    for _,n in ipairs({2,3}) do C.setActionBar(n,false) end
    views[6]=bind("xp",xp,scale)
    for _,n in ipairs({2,3}) do C.setActionBar(n,true) end
    local left,right=views[2].classes.ice[1],views[3].classes.ice[1]
    for i=1,4 do
        assert(left.phases[i]~=right.phases[i] and left.thaw[i]~=right.thaw[i],"adjacent bars duplicate the frost")
    end
    for i,v in ipairs(views) do
        local selected={}
        for seed=1,80 do
            local s={coverSeed=seed}
            local row=snow(v,1,false,s)
            selected[row]=true
            assert(row.path==row.thaw[9] and #row.phases==9 and #row.thaw==9)
            assert(snow(v,1,true,s)==row and row.shown)
            assert(snow(v,.51,true,s)==row and row.path==row.thaw[5] and row.path:find("R05"))
            assert(snow(v,.7,false,s)==row and row.path==row.phases[7])
            assert(not snow(v,0,true,s))
        end
        for _,c in ipairs(v.snowCovers) do
            assert(selected[c],"all four motifs must be reachable")
            local t=c.texture
            if i==1 then
                assert(t.w==572*scale and -t.y<=5.5*scale and -t.y-t.h>=1*scale)
            elseif i==2 or i==3 then
                assert(t.w==562*scale and t.y==-1.5*scale and t.x==0)
                assert(v.frame:GetFrameLevel()==v.frame.anchor:GetFrameLevel())
            elseif i==6 then
                assert(t.w==1020*scale and t.y>=scale)
            end
        end
    end
end
-- Every numbered bar uses the actual grid orientation and its own anchor.
for key,name in pairs(A.actionBarNames) do
    if key~="actionbar" then
        local bar=_G[name]
        local was=bar.visible
        bar.visible=true
        local v=bind(key,top,1)
        assert(v.frame.anchor==bar)
        bar.isHorizontal,bar.w,bar.h=false,45,562
        assert(select(6,A.resolveWeatherProfile(key))=="Blizzard-ActionBar-Vertical")
        bar.isHorizontal,bar.w,bar.h=true,562,45
        bar.visible=was
    end
end
fixture.layout({rows=2})
assert(select(6,A.resolveWeatherProfile("actionbar"))==main.."-6x2-P2")
fixture.layout({rows=1})
caps.LeftEndCap.visible=false
assert(not A.resolveWeatherProfile("actioncapleft") and A.resolveWeatherProfile("actioncapright"))
caps.LeftEndCap.visible=true
local api=SkycoatWeatherProfiles
local paths={"Interface\\AddOns\\Skycoat_Palettes\\Media\\Test.tga"}
local function rejected(id,strip)
    assert(not api.RegisterActionBarPalette(id,{{class="snow",top=strip}}))
end
rejected(top,{depth=3,phases=paths,inset=1.51})
rejected(main,{depth=3,phases=paths,inset=6})
rejected(top,{depth=3,phases=paths,loop={columns=2,rows=2,frames=5,seconds=1}})
bind("actionbar",main,1)
bind("actionbar2",top,1)

-- A fresh client drives the shipped profiles without any test registrations.
C,A,groups=dofile("tests/action_winter_fixture.lua")(6257)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
local driver=A.profileRenderer
local panels=C.actionPanels()
local function displayed(key,asset)
    for _,t in ipairs(panels[key].textures) do
        if t.shown and t.path:find(asset,1,true) then return t end
    end
end
local function loop(key,asset)
    local t=assert(displayed(key,asset),asset)
    for _,g in ipairs(groups) do if g.texture==t then
        assert(g.FlipBook.frames==32 and g.looping=="REPEAT")
        return g
    end end
    error("missing native FlipBook for "..asset)
end
local flakes=loop("actionbar2","GridS01")
local gust=loop("actionbar2","Gusts/GridW02")
local spray=loop("actioncapright","RightS04Slide")
assert(not displayed("actionbar","MainS02") and not panels.xp and not driver:isBound("xp"))
assert(displayed("actioncapleft","LeftS02FullV03") and displayed("actioncapright","RightS02FullV03"))
assert(displayed("actionbar2","GridS02Full").path=="ActionBar/GridS02Full")
assert(driver:isBound("actionbar3") and displayed("actionbar3","GridS02FullV04"))
local rightFlakes=loop("actionbar3","GridS01")
local rightPlays=rightFlakes.plays
assert(rightFlakes.playing)
MainStatusTrackingBarContainer.visible=false
A.weatherProfileChanged("xp")
C.run(.3,30)
assert(displayed("actionbar3","GridS02FullV04") and loop("actionbar3","Gusts/GridW02").playing)
assert(displayed("actionbar","MainS02FullV03") and loop("actionbar","MainS01").playing)
MainStatusTrackingBarContainer.visible=true
A.weatherProfileChanged("xp")
C.run(.3,30)
assert(driver:isBound("actionbar3") and not driver:isBound("actionbar"))
assert(rightFlakes.playing and rightFlakes.plays==rightPlays,"XP visibility restarted the right row")
assert(flakes.playing and gust.playing and spray.playing)
C.command("speed 0")
assert(not flakes.playing and not gust.playing and not spray.playing)
C.command("speed 100")
assert(flakes.playing and gust.playing and spray.playing)
A.setProfileClassEnabled("snow",false)
C.run(.3,30)
assert(not gust.playing and not spray.playing and flakes.playing)
A.setProfileClassEnabled("snow",true)
C.run(.3,30)
assert(gust.playing and spray.playing)
local function toggle(n,state,span)
    C.setActionBar(n,state)
    C.run(.22,60)
    if not span then
        assert(not driver:isBound("xp") and driver:visibleRegionCount("xp")==0 and SkycoatDB.xp)
        for _,g in ipairs(groups) do assert(g.texture.owner~=panels.xp or not g.playing) end
        return
    end
    panels.xp=assert(C.actionPanels().xp)
    local id=xp..(span~="" and "-"..span or "")
    assert(driver:boundLayout("xp")==id and displayed("xp","XP"..span.."S02FullV03"))
    local width=span=="" and 1020 or 510
    assert(panels.xp.w==width and panels.xp.point==(span~="" and span:upper() or nil))
    assert(displayed("xp","XP"..span.."I01Full").w==width)
    assert(loop("xp","XP"..span.."S01").playing and loop("xp","XPW02").playing)
    for _,t in ipairs(panels.xp.textures) do
        if t.shown then assert(t.x==0 and t.w==width,"weather crosses the XP seam") end
    end
end
toggle(3,false,"Right")
toggle(2,false,"")
toggle(3,true,"Left")
toggle(2,true,nil)
toggle(3,false,"Right")
toggle(4,true,"Right")
toggle(4,false,"Right")
A.setProfileClassEnabled("snow",false)
C.run(.3,30)
assert(not displayed("actionbar","MainS02") and not displayed("xp","S02"))
assert(not displayed("xp","XPW02") and loop("xp","XPRightS01").playing and flakes.playing)
A.setProfileClassEnabled("snow",true)
C.run(.3,30)
assert(loop("xp","XPW02").playing and spray.playing)
C.command("weather clear")
C.run(65,30)
assert(not displayed("actionbar","MainS02") and displayed("xp","XPRightS02FullV03") and not displayed("xp","XPW02"))
C.command("simulation 0")
C.command("temperature mild")
C.run(10,30)
assert(displayed("xp","XPRightS02FullV03"))
C.command("simulation 100")
local wet=false
for i=1,240 do
    C.run(.5,30)
    if displayed("actionbar2","GridR05Thaw") and displayed("xp","XPRightR05Thaw") then wet=true end
    if A.runtime.sim.snow==0 then break end
end
C.run(.3,30)
assert(wet and A.runtime.sim.snow==0 and not displayed("actionbar2","GridR05Thaw"))
C.command("module actionbar off")
C.run(.3,30)
assert(not driver:isBound("actionbar2") and not driver:isBound("actioncapleft") and driver:isBound("xp"))
C.setActionBar(2,false)
C.run(.3,30)
assert(driver:boundLayout("xp")==xp)

-- Stable poses never touch geometry or ask Lua to cycle atlas frames.
local host,anchor,p,w,h=A.resolveWeatherProfile("xp")
assert(host and anchor and p and w==1020 and h==13)
C.setActionBar(2,true)
C.command("module actionbar on")
C.run(.3,30)
local grid=bind("actionbar2",top,1)
for _,t in ipairs(grid.frame.textures) do
    for _,fn in ipairs({"GetRect","GetPoint","SetPoint","SetSize","ClearAllPoints"}) do
        t[fn]=function() error("geometry in action bar playback") end
    end
end
local state={coverSeed=28}
snow(grid,1,false,state)
local moving=grid:setClass("snowdrift",1,0,false,false,true)
assert(not moving,"the native wind loop must not schedule Lua draws")
local writes=0
A.countBenchmark=function(label) if label=="Profile texture assignments" then writes=writes+1 end end
for i=1,1200 do
    snow(grid,1,false,state)
    grid:setClass("snowdrift",1,i/60,false,false,true)
end
assert(writes==0)
local subtle=A.newProfilePlayback()
local bar,art,profile,width,height=A.resolveWeatherProfile("actionbar2")
assert(subtle:bind(bar,art,profile,width,height,nil,1))
assert(subtle.classes.snow and subtle.classes.snowfall and not subtle.classes.snowdrift)
print("Action bars: 4 covers, native XP splits, independent clocks and no texture reassignments over 1200 stable poses.")
