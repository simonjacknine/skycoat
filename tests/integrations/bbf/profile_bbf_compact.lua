-- BBF Forever 2.2.5, noPortrait.lua and shared/pixelBorderLayout.lua.
local C,A,t,_,stats,_,groups = dofile("tests/fixtures/bbf_fixture.lua")(true)
local bbf,art=C.addons.Skycoat_BetterBlizzFrames.bbf,A.profileArtwork
local forever="Interface\\AddOns\\BetterBlizzFrames\\media\\foreverTextures\\PortraitOff-"
local blizz="Interface\\AddOns\\BetterBlizzFrames\\media\\blizzTex\\UI-HUD-UnitFrame-Player-PortraitOff-"
local secret={}
issecretvalue=function(value) return rawequal(value,secret) end
local function noMeasure() error("geometry read in combat") end
for _,key in ipairs({"player","target"}) do
    local player=key=="player"
    local owner=player and PlayerFrame or TargetFrame
    local container=player and owner.PlayerFrameContainer or t
    local begin,watch,visible=art.observer(key,{player and "UI-HUD-UnitFrame-Player-PortraitOn"
        or "UI-HUD-UnitFrame-Target-PortraitOn-C60"})
    local function inspect()
        assert(begin())
        return bbf.compact(key,owner,container,watch,visible)
    end
    assert(inspect()==nil)
    owner.scale=.64
    if player then
        local hidden=C.native(UIParent,"Frame",0,0,1,1)
        hidden.visible=false
        container.parent=hidden
        container.AlternatePowerFrameTexture.alpha=0
    else
        container.alpha=0
    end
    local host=C.native(owner,"Frame",owner.x,owner.y,232,100)
    owner.noPortraitMode=host
    local rim=C.native(host,"Texture",owner.x+(player and 31 or -31),owner.y-11,254,46)
    host.Texture=rim
    function rim:GetTextureFileID() return self.fileID end
    function rim:GetTexture() return self.file end
    function rim:GetVertexColor() return 1,1,1,self.opacity or 1 end
    function rim:GetVertexOffset() return 0,0 end
    function rim:GetNumMaskTextures() return 0 end
    function rim:GetTexCoord()
        if self.flip then return 1,0,1,1,0,0,0,1 end
        return 0,0,0,1,1,0,1,1
    end
    rim.flip=not player
    local view=A.newProfilePlayback(key)
    local function check(style,bottom)
        local spec=assert(inspect(),key.." missing "..style)
        assert(spec.style==style and spec.parent==host and art.near(spec.bottom,bottom))
        local p,a,profile,w,h=A.resolveWeatherProfile(key)
        assert(p==host and a==spec.anchor and profile and w==spec.width and h==spec.height)
        assert(bbf.compactVisible(key,owner,container,spec))
        assert(view:bind(p,a,profile,w,h,nil,3,A.profileVariant(profile,key)))
        assert(view.frame.anchor==a and view.frame.mouse==false and view.frame.wheel==false)
        assert(view.classes.snow and view.classes.sand and view.classes.rain)
        for _,id in ipairs({"ice","rainfilm"}) do
            for index,y in ipairs({spec.top,spec.bottom}) do
                local rail=view.classes[id][index].texture
                assert(art.near(rail.x,spec.left) and art.near(rail.x+rail.w,spec.right))
                assert(art.near(-rail.y+rail.h/2,y))
            end
        end
        return spec
    end
    local function playback(spec)
        local driver=A.profileRenderer
        if not player then TargetFrame.spellbar:SetShown(true) end
        A.weatherProfileChanged(key)
        local layout=select(6,A.resolveWeatherProfile(key))
        for _,weather in ipairs({"night snow heavy","day rain heavy","day sandstorm heavy"}) do
            C.command("test "..weather)
            C.run(.75,60)
            assert(driver:matchesAnchor(key,layout,host,spec.anchor))
            assert(driver:visibleRegionCount(key)>0,key.." inactive during "..weather)
        end
        if not player then
            local wind
            for _,group in ipairs(groups) do
                local texture=group.texture
                if group.playing and texture.owner.parent==host and texture.path:find("TrackerD01",1,true) then
                    assert(not texture.path:find("Spill"),"falling sand crossed the cast bar")
                    wind=texture
                end
            end
            assert(wind and wind.shown,spec.style.." lost airborne sand above the cast bar")
            TargetFrame.spellbar:SetShown(false)
        end
    end
    for _,root in ipairs({forever,blizz}) do
        for _,name in ipairs({"Large","Large-Alt","Large-Unified","Large-Alt-Unified","Minus"}) do
            rim.file=root..name..".png"
            local maxY=name=="Minus" and 63 or name:find("Alt") and 125 or 95
            local spec=check(name:find("Unified") and "noPortraitBig" or "noPortrait",
                46*(maxY-(root==blizz and 1 or 0))/128)
            assert(spec.anchor==rim and spec.left>63 and spec.right<=191 and spec.top==46/32)
        end
    end
    local function reject(region,field,value)
        local old=region[field]
        region[field]=value
        assert(inspect()==false,"accepted "..key.." "..field)
        assert(not A.resolveWeatherProfile(key),"fell through to native artwork")
        region[field]=old
    end
    reject(rim,"flip",player)
    reject(rim,"file",forever.."Unknown.png")
    reject(rim,"atlas","OtherArt")
    reject(rim,"atlas",secret)
    reject(rim,"w",247)
    reject(rim,"alpha",0)
    reject(rim,"opacity",0)
    if player then reject(owner,"state","vehicle") end
    reject(host,"visible",false)
    reject(host,"scale",.8)
    -- BBF's own SetTexture hook records the path for FitArtBackground.
    -- The resource-less Minus sheet has a shallower lower contact.
    host.Background=C.native(owner,"Texture",owner.x,owner.y,127,30)
    rim.bbfArtHooked,rim.bbfArtBackground=true,host.Background
    rim.file,rim.fileID,rim.bbfArtPath=nil,8888,forever.."Minus.png"
    local minus=check("noPortrait",46*63/128)
    playback(minus)
    function rim:GetTextureFilePath() return self.path end
    rim.path=blizz.."Large"
    check("noPortrait",46*94/128)
    reject(rim,"path","Interface/AddOns/Other/Large.png")
    reject(rim,"path","Interface/TargetingFrame/UI-TargetingFrame.blp")
    reject(rim,"path",secret)
    rim.path=nil
    rim.fileID=0
    check("noPortrait",46*63/128)
    reject(rim,"bbfArtPath",secret)
    reject(rim,"bbfArtBackground",nil)
    reject(rim,"file",forever.."Unknown.png")
    reject(rim,"atlas","OtherArt")
    reject(rim,"fileID",secret)
    rim.bbfArtPath=blizz.."Large-Unified.png"
    assert(not bbf.compactVisible(key,owner,container,minus))
    -- Independently pixel-snapped edges at a fractional UI scale.
    rim.bbfPixelRounded=true
    owner.w,host.w,rim.w,rim.h=232.2,232.2,253.75,46.25
    check("noPortraitBig",46.25*47/64)
    owner.w,host.w,rim.w,rim.h=232,232,254,46
    rim.bbfArtPath=nil
    rim.file=forever.."Large.png"
    local normal=check("noPortrait",46*95/128)
    playback(normal)
    C.combat,rim.GetRect=true,noMeasure
    assert(bbf.compactVisible(key,owner,container,normal))
    rim.parent=owner
    assert(not bbf.compactVisible(key,owner,container,normal))
    rim.parent,rim.GetRect,C.combat=host,nil,false
    rim.file,rim.alpha=nil,0
    local x=owner.x+(player and 35 or -35)
    local hp=C.native(owner,"Frame",x,owner.y-2,130,22)
    local mana=C.native(owner,"Frame",x,owner.y-18,130,8)
    owner.bbfPixelHealthBox,owner.bbfPixelManaBox=hp,mana
    local px=PixelUtil.GetPixelToUIUnitFactor()/owner.scale
    hp.edges={C.native(hp,"Texture",x,hp.y+11+px/2,130+2*px,px)}
    local spec=check("pixel",31+px)
    playback(spec)
    assert(spec.anchor==hp and spec.left==-px and spec.right==130+px)
    if not player then
        C.unitTargetExists,owner.visible=false,false
        assert(not A.resolveWeatherProfile(key))
        local p,a,_,_,_,_,_,_,dormant=A.resolveWeatherProfile(key,true)
        assert(p==host and a==hp and dormant)
        C.unitTargetExists,owner.visible=true,true
    end
    mana.visible=false
    assert(not bbf.compactVisible(key,owner,container,spec))
    check("pixel",22+px)
    mana.visible,mana.w=true,90
    check("pixel",22+px)
    mana.w=130
    -- BBF.PixelBorderGeometry snaps the default one-unit gap and ManaY
    -- independently. A positive offset can slide the joined resource
    -- box under the health bar without separating the two outer edges.
    local function snap(value) return math.floor(value/px+.5)*px end
    local function moveMana(offset)
        mana.y=hp.y-(hp.h+mana.h)/2-snap(1)+snap(offset)
    end
    moveMana(2)
    check("pixel",hp.h+mana.h+snap(1)-snap(2)+px)
    mana.x=hp.x+px
    check("pixel",hp.h+px)
    mana.x=hp.x
    moveMana(12)
    check("pixel",hp.h+px)
    moveMana(-12)
    check("pixel",hp.h+px)
    moveMana(29)
    local above=check("pixel",hp.h+px)
    assert(art.near(above.top,hp.h+snap(1)-snap(29)-px),"exposed mana top missed")
    local edge=hp.edges[1]
    owner.scale=1
    local small=PixelUtil.GetPixelToUIUnitFactor()
    edge.h,edge.w=small,130+2*small
    mana.y=hp.y-15-3*small
    check("pixel",30+4*small)
    owner.scale,edge.h,mana.y=.64,px,owner.y-18
    edge.w=130+2*px
    reject(hp,"visible",false)
    reject(hp,"scale",.7)
    reject(hp.edges[1],"h",0)
    reject(hp.edges[1],"w",130)
    if player then reject(owner,"state","vehicle") end
    C.combat=true
    hp.GetRect,mana.GetRect,host.GetRect=noMeasure,noMeasure,noMeasure
    assert(bbf.compactVisible(key,owner,container,spec))
    hp.edges[1]=C.native(hp,"Texture",edge.x,edge.y,edge.w,edge.h)
    assert(not bbf.compactVisible(key,owner,container,spec),"stale pixel edge reused in combat")
    hp.edges[1]=edge
    function edge:GetVertexColor() return 1,1,1,0 end
    assert(not bbf.compactVisible(key,owner,container,spec),"invisible pixel edge reused in combat")
    edge.GetVertexColor=nil
    rim.parent=owner
    assert(not bbf.compactVisible(key,owner,container,spec),"pixel mode lost its BBF rim")
    rim.parent=host
    hp.parent=host
    assert(not bbf.compactVisible(key,owner,container,spec))
    hp.parent,C.combat=owner,false
    hp.GetRect,mana.GetRect,host.GetRect=nil,nil,nil
end
assert(stats.scans==0)
print("BBF compact player/target rims, alternate resources and pixel boxes passed.")
