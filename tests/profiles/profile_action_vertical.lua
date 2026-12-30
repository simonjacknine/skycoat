local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(6257)
local vertical="Blizzard-ActionBar-Vertical"
local function profile(n)
    local host,anchor,p,w,h,id=A.resolveWeatherProfile("actionbar"..n)
    assert(host==(n==4 and MultiBarRight or MultiBarLeft) and anchor==host and id==vertical,
        "expected the vertical winter profile on bar "..n)
    assert(w==45 and h==562 and p.width==45 and p.height==562)
    return p
end
C.verticalBars(false)
local four=profile(4)
assert(not A.resolveWeatherProfile("actionbar5"))
C.verticalBars(true)
local five=profile(5)
assert(profile(4)==four and five~=four)
local register=SkycoatWeatherProfiles.RegisterActionBarPalette
assert(not register(vertical,nil,"actionbar9") and not register(vertical,nil,false))
assert(not register("UI-HUD-ActionBar-Frame-Vertical",nil,"actionbar5"))
assert(not register(vertical,{{class="snow",top={depth=5}}},"actionbar4"))
assert(profile(4)==four and profile(5)==five)
for key in pairs(A.actionBarNames) do
    assert(A.hasWeatherProfile(key,vertical))
end
for _,scale in ipairs({.75,1,1.5}) do
    local function bind(n,tier)
        local bar=n==4 and MultiBarRight or MultiBarLeft
        local view=A.newProfilePlayback()
        assert(view:bind(bar,bar,profile(n),45*scale,562*scale,nil,tier))
        assert(not view.frame.mouse and not view.frame.wheel and view.frame:GetParent()==UIParent)
        local left,right=(n==4 and 2 or 4)*scale,(n==4 and 4 or 2)*scale
        local flows=view.classes.rainfilm
        assert(#flows>=2)
        for _,amount in ipairs({1,.38,.07,0}) do
            assert(not view:setClass("rainfilm",amount,0,true,false,false))
            for _,r in ipairs(flows) do
                assert(r.loop and #r.phases==1 and not r.frameSeconds)
                assert(r.texture.point~="BOTTOMLEFT","residual water hangs in the air above the bar")
                if amount>0 then
                    assert(r.shown and r.repeatGroup.playing and r.texture.alpha==math.ceil(amount*32)/32)
                else assert(not r.shown and not r.repeatGroup.playing) end
            end
        end
        for _,class in ipairs({"ice","snow","snowfall","snowdrift","fog"}) do
            local rows=view.classes[class]
            if class=="snowdrift" and tier==1 then assert(not rows)
            else
                assert(#rows==3,"one continuous head and two sides per weather layer")
                if class=="snowdrift" then
                    for i,row in ipairs(rows) do
                        local strip=i==1 and "Head" or "Flank"
                        assert(#row.phases==3 and row.phases[1]:find("Gusts\\"..strip.."W02",1,true))
                    end
                end
                local head,l,r=rows[1].texture,rows[2].texture,rows[3].texture
                assert(head.point=="BOTTOMLEFT" and head.relative=="TOPLEFT" and head.y==0)
                assert(head.x==-left and head.w==45*scale+left+right)
                assert(l.point=="TOPRIGHT" and l.relative=="TOPLEFT" and l.w==left)
                assert(r.point=="TOPLEFT" and r.relative=="TOPRIGHT" and r.w==right)
                assert(l.x==0 and l.y==0 and r.x==0 and r.y==0 and l.h==562*scale and r.h==l.h)
            end
        end
        for _,t in ipairs(view.frame.textures) do
            for _,name in ipairs({"GetRect","GetPoint","SetPoint","SetSize","ClearAllPoints"}) do
                t[name]=function() error("geometry during playback") end
            end
        end
        local function snow(amount,thaw,phase)
            assert(not view:setClass("snow",amount,0,thaw,false,false,.1,false))
            for _,row in ipairs(view.classes.snow) do
                assert(#row.phases==9 and #row.thaw==9 and row.thaw[9]==row.phases[9])
                if phase then
                    assert(row.shown and row.texture.path:find("ActionBarVertical/Bar"..n,1,true))
                    assert(row.path:find(phase,1,true),row.path)
                else assert(not row.shown) end
            end
        end
        for i=1,8 do snow((i-.5)/9,false,"S02Grow"..i) end
        snow(1,false,"S02Full")
        snow(1,true,"S02Full")
        for i=8,1,-1 do snow((i-.5)/9,true,"R05Thaw"..i) end
        snow(0,true)
        if scale==1 and tier==3 then
            local function pose(t)
                for _,class in ipairs({"ice","snow","snowfall","snowdrift"}) do
                    assert(not view:setClass(class,1,t,false,false,class=="snowfall" or class=="snowdrift"))
                end
            end
            pose(0)
            for _,t in ipairs(view.frame.textures) do
                t.SetTexture=function() error("reassigned a stable texture") end
                t.SetTexCoord=function() error("cycled native atlas cells in Lua") end
            end
            for i=1,1200 do pose(i/60) end
        end
        return left,right
    end
    for _,tier in ipairs({1,3}) do
        local inner4,outer4=bind(4,tier)
        local _,inner5=bind(5,tier)
        assert(5*scale-inner4-inner5==scale and outer4<5*scale)
    end
end
assert(register(vertical,nil,"actionbar5") and not A.resolveWeatherProfile("actionbar5"))
assert(profile(4)==four,"scoped unregister must keep the other bar")
assert(select(6,A.resolveWeatherProfile("actionbar2"))=="Blizzard-ActionBar-Horizontal")

-- Use the installed TOCs and real event handlers. Enabling bar 5 in
-- mid-snow must pick up the existing material without resetting bar 4.
local groups
C,A,groups=dofile("tests/fixtures/action_winter_fixture.lua")(6257,false,false)
C.verticalBars(false)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
local driver=A.profileRenderer
local function count(panel,pattern)
    local n=0
    for _,t in ipairs(panel.textures) do
        if t.shown and t.path:find(pattern,1,true) then n=n+1 end
    end
    return n
end
local function loops(panel,expected)
    local found=0
    for _,g in ipairs(groups) do
        if g.texture.owner==panel and g.playing and g.looping=="NONE" then
            assert(g.texture.path=="IceWind/Flank" or g.texture.path=="IceWind/Head")
        elseif g.texture.owner==panel and g.playing then
            local path=g.texture.path
            local frames=path:find("W01",1,true) and 16 or path:match("^Fog/") and 128 or path:find("S04Slide",1,true) and 64 or 32
            assert(g.FlipBook.frames==frames and g.looping=="REPEAT")
            found=found+1
        end
    end
    assert(found==expected,"unexpected running native loops "..found)
end
local panels=C.actionPanels()
local right=assert(panels.actionbar4)
assert(not panels.actionbar5 and count(right,"S02Full")==3)
loops(right,12)
MultiBarLeft:SetShown(true)
C.run(.25,60)
local left=assert(C.actionPanels().actionbar5)
assert(count(left,"S02Full")==3 and count(right,"S02Full")==3)
assert(count(left,"I01Full")==3 and count(right,"I01Full")==3)
loops(left,12)
C.command("speed 0")
loops(left,0)
loops(right,0)
C.command("speed 100")
loops(left,12)
MultiBarLeft:SetShown(false)
C.run(.25,60)
assert(not driver:isBound("actionbar5") and count(left,"Bar5")==0)
loops(left,0)
loops(right,12)
assert(count(right,"S02Full")==3)
C.verticalBars(true,.75)
C.run(.3,30)
panels=C.actionPanels()
left,right=panels.actionbar5,panels.actionbar4
assert(left:GetEffectiveScale()==.75 and right:GetEffectiveScale()==.75)
A.setProfileClassEnabled("snow",false)
C.run(.3,30)
for _,panel in ipairs({left,right}) do
    assert(count(panel,"S02")==0 and count(panel,"W02")==0)
    loops(panel,7)
end
A.setProfileClassEnabled("snow",true)
C.command("weather clear")
C.run(65,30)
loops(right,0)
loops(left,0)
C.command("simulation 0")
C.command("temperature mild")
C.run(10,30)
assert(count(left,"S02Full")==3 and count(right,"S02Full")==3)
C.command("simulation 100")
local thaw=false
for _=1,240 do
    C.run(.5,30)
    if count(left,"R05Thaw")==3 and count(right,"R05Thaw")==3 then thaw=true end
    if A.runtime.sim.snow==0 then break end
end
C.run(.3,30)
assert(thaw and A.runtime.sim.snow==0 and count(left,"R05")==0 and count(right,"R05")==0)
MultiBarLeft.isHorizontal,MultiBarLeft.w,MultiBarLeft.h=true,562,45
C.layout("UI_SCALE_CHANGED")
C.run(.3,30)
assert(driver:boundLayout("actionbar5")=="Blizzard-ActionBar-Horizontal")
assert(driver:boundLayout("actionbar4")==vertical)
MultiBarRight.numButtonsShowable,MultiBarRight.h=10,468
C.layout("UI_SCALE_CHANGED")
C.run(.3,30)
assert(driver:boundLayout("actionbar4")==vertical.."-1x10-P2")
C.command("module actionbar off")
C.run(.3,30)
assert(not driver:isBound("actionbar5") and driver:boundLayout("xp")=="UI-HUD-ExperienceBar-Frame")
