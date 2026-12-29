-- Both addons load from their TOCs. Exercise the fitted strips as well as
-- the production driver's ownership of the ledge above the main bar.
local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(6257)
local function bind(key,scale,count,moving)
    local host,anchor,profile,w,h,_,side=A.resolveWeatherProfile(key)
    local view=A.newProfilePlayback()
    assert(host and view:bind(host,anchor,profile,w*scale,h*scale,side,3),key)
    assert(not view.frame.mouse and not view.frame.wheel)
    local sand,storm=view.classes.sand,view.classes.sandstorm
    local cap=key:match("^actioncap")
    moving=moving or count
    assert(#sand==count and #storm==moving+(cap and 1 or 0),key.." must use continuous strips")
    for _,wet in ipairs({false,true}) do
        assert(not view:setClass("sand",.375,0,wet))
        for _,r in ipairs(sand) do
            assert(not r.path:find("Flank",1,true),"sand stuck to an upright edge")
            assert(#r.phases==8 and #r.thaw==8 and r.phases[3]~=r.thaw[3])
            assert(r.shown and r.path==(wet and r.thaw[3] or r.phases[3]))
        end
    end
    for _,amount in ipairs({.01,1,0}) do
        assert(not view:setClass("sandstorm",amount,0,false,false,true))
        for i=1,moving do
            local r=storm[i]
            assert(r.loop and r.loop.byAmount and #r.phases>1)
            if amount==0 then assert(not r.shown and not r.repeatGroup.playing)
            else
                assert(r.shown and r.repeatGroup.playing and r.path==r.phases[math.ceil(amount*#r.phases)])
            end
        end
    end
    for _,r in ipairs(sand) do assert(r.shown,"the storm stopped and cleared the deposit") end
    -- On fitted bars only the rows above the ledges turn. Both exposed
    -- ends (also on stepped grids) keep their downward grain streams.
    view:setClass("sandstorm",1,0,true,false,true,nil,nil,nil,{sandWest=true})
    for i=1,moving do
        local r=storm[i]
        assert(r.path==r.thaw[3] and r.path:match("D01Gale.tga$"))
        assert(r.repeatGroup:IsReverse()==(i<=count),r.path)
    end
    return view
end

C.verticalBars(true)
for _,scale in ipairs({.75,1}) do
    for _,key in ipairs({"actionbar","actionbar2","actionbar3"}) do
        local main=key=="actionbar"
        local view=bind(key,scale,1,3)
        for _,class in ipairs({"sand","sandstorm"}) do
            local t=view.classes[class][1].texture
            assert(t.point=="BOTTOMLEFT" and t.relative=="TOPLEFT")
            assert(t.x==0 and t.w==(main and 572 or 562)*scale)
            assert(t.y<=0 and -t.y<=(main and 5.5 or 1.5)*scale)
        end
        local rows=view.classes.sandstorm
        local l,r=rows[2].texture,rows[3].texture
        assert(l.path:find("ShortFlankD01") and r.path:find("ShortFlankD01"))
        assert(l.w==(main and 5.5 or 5)*scale and r.w==(main and 3.5 or 5)*scale)
        assert(l.x==-l.w and r.x==(main and 572 or 562)*scale)
        assert(l.y==0 and r.y==0 and l.h==(main and 56 or 45)*scale and r.h==l.h)
    end
    for _,n in ipairs({4,5}) do
        local view=bind("actionbar"..n,scale,1,3)
        local left,right=(n==4 and 2 or 4)*scale,(n==4 and 4 or 2)*scale
        local bank=view.classes.sand[1].texture
        assert(bank.point=="BOTTOMLEFT" and bank.x==0 and bank.y==0 and bank.w==45*scale)
        local rows=view.classes.sandstorm
        local head,l,r=rows[1].texture,rows[2].texture,rows[3].texture
        assert(head.path:find("Sand/HeadD01"))
        assert(head.point=="BOTTOMLEFT" and head.x==-left and head.y==0 and head.w==51*scale)
        assert(l.path:find("Sand/FlankD01") and r.path:find("Sand/FlankD01"))
        assert(l.point=="TOPRIGHT" and l.relative=="TOPLEFT" and l.w==left and l.h==562*scale)
        assert(r.point=="TOPLEFT" and r.relative=="TOPRIGHT" and r.w==right and r.h==562*scale)
    end
end

-- Eleven occupied cells leave a second ledge one pitch lower. Only the
-- deposits take windows from the continuous master, never the FlipBooks.
local grid=MultiBarBottomLeft
grid.numButtonsShowable,grid.numRows,grid.w,grid.h=11,4,139,186
local stepped=bind("actionbar2",1,2,4)
for _,class in ipairs({"sand","sandstorm"}) do
    local a,b=stepped.classes[class][1].texture,stepped.classes[class][2].texture
    assert(a.x==0 and a.w==92 and b.x==94 and b.w==45 and b.y==a.y-47)
    if class=="sand" then assert(a.uv[2]<b.uv[1]) end
end
local right=stepped.classes.sandstorm[4].texture
assert(right.x==139 and right.y==-47 and right.h==139)
grid.isHorizontal,grid.w,grid.h=false,186,139
local column=bind("actionbar2",1,1,4).classes.sandstorm
assert(column[3].texture.h==92 and column[4].texture.y==-94 and column[4].texture.h==45)

local artwork={}
for _,figure in ipairs({"Gryphon","Wyvern"}) do
    for _,side in ipairs({"Left","Right"}) do
        C.setActionCap(side,figure,figure=="Gryphon" and 7948328 or 7948326)
        local view=bind("actioncap"..side:lower(),1,1)
        local path=view.classes.sand[1].phases[8]
        assert(not artwork[path],"each sculpture needs its own deposition mask")
        artwork[path]=true
        local wind,spill=unpack(view.classes.sandstorm)
        local name=(figure=="Wyvern" and "Wyvern" or "")..side
        assert(wind.texture.path=="Sand/"..name.."D01Gale")
        local a,b=wind.texture,spill.texture
        assert(a.x==b.x and a.y==b.y and a.w==b.w and a.h==b.h)
        assert(spill.loop.gust and spill.loop.support=="sand" and not spill.loop.byAmount)
        assert(not spill.loop.reverseWest and not spill.repeatGroup:IsReverse())
        assert(spill.thaw==spill.phases and #spill.phases==6)
        assert(spill.book.frames==16 and spill.repeatGroup~=wind.repeatGroup)
        for i,letter in ipairs({"A","B","C","D","E","F"}) do
            assert(spill.phases[i]==path:gsub("D02P8%.tga$","D01Spill"..letter..".tga"))
        end
        local s=A.newWeatherState(6257)
        s.kind,s.blow,s.dust="sand",1,.375
        view:setClass("sandstorm",1,0,true,false,true,nil,nil,nil,s)
        assert(wind.shown and spill.shown and spill.repeatGroup.playing)
        s.dust=0
        view:setClass("sandstorm",1,0,true,false,true,nil,nil,nil,s)
        assert(wind.shown and not spill.shown and not spill.repeatGroup.playing)
    end
end

-- Resolve each XP span with the same neighbouring bars as the driver.
for _,side in ipairs({"Left","","Right"}) do
    C.setActionBar(2,side=="Right")
    C.setActionBar(3,side=="Left")
    local wind=bind("xp",1,1).classes.sandstorm[1]
    assert(wind.texture.path=="Sand/XP"..side.."D01Gale")
end

-- A storm must not paint through a neighbouring bar or over a hidden XP
-- half, even when the exposed span changes while the storm is running.
C,A=dofile("tests/fixtures/action_winter_fixture.lua")(6257)
C.command("test day sandstorm heavy")
C.run(10,30)
local art=MainStatusTrackingBarContainer.BarFrameTexture
local function surface(panel,name,width,y)
    local bank,air,flanks=false,false,0
    for _,t in ipairs(panel.textures) do
        if t.shown and t.path:find("Sand/ShortFlankD01",1,true) then
            flanks=flanks+1
        elseif t.shown and t.path:find("Sand/",1,true) then
            assert(t.point=="BOTTOMLEFT" and t.relative=="TOPLEFT" and t.x==0 and t.w==width)
            if y then
                assert(t.y==y,"XP sand crossed the rim")
                local moving=t.path:find("D01",1,true)
                assert(t.h==(moving and 33.5 or 13),"XP sand flight and contact need different heights")
            end
            bank=bank or t.path:find("Sand/"..name.."D02",1,true)
            air=air or t.path:find("Sand/"..name.."D01",1,true)
        elseif t.shown and t.path:find("W01",1,true) then
            error("unexpected extra wind during a sandstorm on "..name)
        end
    end
    assert(bank and air,"missing deposit or airborne sand on "..name)
    assert(flanks==(y and 0 or 2),"falling grains must stay on the bar sides")
end
local function exposure(left,right,side)
    C.setActionBar(2,left)
    C.setActionBar(3,right)
    C.run(.4,30)
    local panels=C.actionPanels()
    assert(not A.profileRenderer:isBound("actionbar"))
    assert(A.profileRenderer:isBound("actionbar2")==left)
    assert(A.profileRenderer:isBound("actionbar3")==right)
    if left then surface(panels.actionbar2,"Grid",562) end
    if right then surface(panels.actionbar3,"GridB",562) end
    if not side then
        assert(not A.profileRenderer:isBound("xp"))
        return
    end
    local width=side=="" and art.w or art.w/2
    local panel=assert(panels.xp)
    assert(panel.w==width and panel.point==(side~="" and side:upper() or nil))
    surface(panel,"XP"..side,width,art.h==17 and -.75 or 1.25)
end
for _,width in ipairs({1020,1192}) do
    art.w,art.h=width,width==1192 and 17 or 13
    C.layout("UI_SCALE_CHANGED")
    exposure(true,true,nil)
    exposure(false,true,"Left")
    exposure(false,false,"")
    exposure(true,false,"Right")
    exposure(true,true,nil)
end
MainStatusTrackingBarContainer.visible=false
A.weatherProfileChanged("xp")
C.verticalBars(true)
C.run(.4,30)
assert(A.profileRenderer:isBound("actionbar"))
surface(C.actionPanels().actionbar,"Main",572)

-- A real weather change must leave the supported bank in place while
-- removing both side streams, including those on the mirrored column.
C.command("weather clear")
C.run(10,30)
local panels=C.actionPanels()
for _,key in ipairs({"actionbar","actionbar2","actionbar3","actionbar4","actionbar5"}) do
    local ledges=0
    for _,t in ipairs(panels[key].textures) do
        if t.shown and t.path:find("Sand/",1,true) then
            assert(t.point=="BOTTOMLEFT" and t.path:find("D02",1,true))
            ledges=ledges+1
        end
    end
    assert(ledges==1,key.." did not retain exactly one supported sand bank")
end
