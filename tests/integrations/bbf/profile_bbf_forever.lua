-- The two Big Healthbar options share a 198 x 71 canvas, but only XL
-- keeps the original top contact. Changing mana must not move either rim.
local C,A,t,layout,stats,units=dofile("tests/fixtures/bbf_fixture.lua")(true)
local p=PlayerFrame.PlayerFrameContainer
local rim=p.FrameTexture
local root="Interface\\AddOns\\BetterBlizzFrames\\media\\foreverTextures\\Player-PortraitOn"
local stock=select(3,A.resolveWeatherProfile("player"))
local atlas=rim.atlas
function rim:GetTexture() return self.file end
function rim:SetTexture(file) self.atlas,self.file=nil,file end
function rim:GetVertexOffset() return self.warp or 0,0 end
rim.bbfPixelRounded=true
local driver=A.profileRenderer
local function both(suffix)
    rim:SetTexture(root..suffix..".png")
    layout(suffix)
    C.event("PLAYER_TARGET_CHANGED")
    C.run(.5,60)
end
local function active(key)
    return driver:isBound(key) and driver:visibleRegionCount(key)>0
end
local function check(key,top)
    local player=key=="player"
    local host=player and p or t
    local parent,anchor,profile,w,h,id=A.resolveWeatherProfile(key)
    assert(parent==host and anchor==host.FrameTexture and profile and w==198 and h==71)
    assert(driver:matchesAnchor(key,id,host,anchor) and active(key),key.." failed playback")
    assert(select(3,A.resolveWeatherProfile(key))==profile,"repeated resolution rebuilt the fit")
    local view=A.newProfilePlayback(key)
    assert(view:bind(parent,anchor,profile,w,h,nil,3,1))
    assert(view.frame.mouse==false and view.frame.wheel==false)
    for _,class in ipairs({"ice","rain","rainfilm","snow","snowfall","sand","sandstorm","wind","fog"}) do
        assert(view.classes[class],key.." missing "..class)
    end
    if not top then return end
    local near=A.profileArtwork.near
    -- Measured intersections of the two straight ledges with the gold rim.
    -- The lower contact is further under the portrait than either top.
    for i,y in ipairs({top,60}) do
        local film=view.classes.rainfilm[i].texture
        local join=i==2 and 59 or top==19.5 and 66 or 69.5
        assert(near(-film.y+film.h/2,y) and near(film.x,player and join or 2.5))
        assert(near(film.x+film.w,player and 195.5 or 198-join))
    end
    local frost
    for _,row in ipairs(view.classes.ice) do
        if row.phases[1]:find("PortraitFrost",1,true) then frost=row.texture end
    end
    assert(frost and near(frost.x+frost.w/2,player and 36.5 or 161.5))
    assert(near(-frost.y+frost.h/2,35.5) and near(frost.w,60) and near(frost.h,60))
    assert(#view.classes.wind==1 and view.classes.wind[1].texture.w>=198)
end
C.command("test night snow heavy")
for _,mana in ipairs({"","-NoMana"}) do
    local scale=mana=="" and 1 or .75
    units.scale("player",scale)
    units.scale("target",scale)
    for _,case in ipairs({{"-BigHealthbar"},{"-NoNameBg",29.5},{"-BigHealthbar-Reduced",19.5}}) do
        both(case[1]..mana)
        check("player",case[2])
        check("target",case[2])
    end
end
for _,weather in ipairs({"day rain heavy","day sandstorm heavy"}) do
    C.command("test "..weather)
    C.run(.75,60)
    assert(active("player") and active("target"))
end
local reads=stats.reads
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
both("-BigHealthbar")
assert(not active("player") and not active("target"),"a lower ledge cannot follow an XL switch in combat")
both("-BigHealthbar-Reduced")
assert(active("player") and active("target") and stats.reads==reads)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
both("-NoMana")
check("player")
check("target")
rim:SetTexture("Interface/AddOns/Other/Player-PortraitOn-NoMana.png")
assert(not A.resolveWeatherProfile("player"))
rim:SetTexture(root.."-BigHealthbar.png")
rim.warp=1
assert(not A.resolveWeatherProfile("player"),"warped player art")
rim.warp=nil
rim.atlas,rim.file=atlas,nil
assert(select(3,A.resolveWeatherProfile("player"))==stock and not stock.bbfSpec)
assert(stats.scans==0)
print("Forever Big, XL, No Mana and No Name Border use distinct verified contacts on both units.")
