-- BetterBlizzFrames Forever 2.2.5, MakeClassicFrame and ClassicBigTargetTexture.
local classicAPI={UpdateClassicHDElite=function() end}
BBF=classicAPI
local C,A,t,_,stats=dofile("tests/fixtures/bbf_fixture.lua")(true)
local targetDragon
local bbf,art=C.addons.Skycoat_BetterBlizzFrames.bbf,A.profileArtwork
local root="Interface\\AddOns\\BetterBlizzFrames\\media\\classicTextures\\"
local native="Interface\\TargetingFrame\\UI-TargetingFrame"
GetFileIDFromPath=function(path)
    if path:lower()==native:lower()..".blp" then return 1234567 end
end
local secret={}
issecretvalue=function(value) return rawequal(value,secret) end
for _,key in ipairs({"player","target"}) do
    local player=key=="player"
    local owner=player and PlayerFrame or TargetFrame
    local container=player and owner.PlayerFrameContainer or t
    local begin,watch,visible=art.observer(key,{player and "UI-HUD-UnitFrame-Player-PortraitOn"
        or "UI-HUD-UnitFrame-Target-PortraitOn-C60"})
    local function inspect()
        assert(begin())
        return bbf.classic(key,owner,container,watch,visible)
    end
    assert(inspect()==nil)
    container.FrameTexture.alpha=0
    local host=C.native(owner,"Frame",owner.x,owner.y,232,100)
    local rim=C.native(host,"Texture",owner.x+(player and -19 or 20),owner.y-8,232,100)
    owner.ClassicFrame,host.Texture=host,rim
    local l,r=player and 1 or .09375,player and .09375 or 1
    function rim:GetTexCoord()
        local left,right=l,r
        if self.flip then left,right=r,l end
        return left,0,left,.78125,right,0,right,.78125
    end
    function rim:GetTexture() return self.file end
    function rim:GetTextureFileID() return self.fileID end
    function rim:GetTextureFilePath() return self.path end
    function rim:GetVertexColor() return 1,1,1,self.opacity or 1 end
    function rim:GetVertexOffset() return self.warp or 0,0 end
    function rim:GetNumMaskTextures() return self.count or 0 end
    function rim:SetTexture(file)
        if self.opaqueOnly then self.file=nil else self.file=file end
    end
    function rim:SetColorTexture() self.file=nil end
    local function expectContour(prepared,name)
        local compatible,contour=bbf.classicVisible(key,owner,container,prepared)
        assert(compatible and contour==name)
        compatible,contour=bbf.visible(key,owner,container,host,rim,prepared)
        assert(compatible and contour==name)
    end
    local function check(file,style)
        rim.file=file
        local spec=assert(inspect(),file)
        assert(spec.style==style and spec.parent==host and spec.anchor==rim,file or style)
        assert(spec.width==rim.w and spec.height==100)
        local parent,anchor,profile,w,h=A.resolveWeatherProfile(key)
        assert(parent==host and anchor==rim and profile and w==rim.w and h==100,file)
        expectContour(profile.bbfSpec,spec.ornament or "classic")
        if not spec.hd then
            local shape=spec.ornament or "classic"
            assert(profile.contour==shape and profile.width==232 and profile.height==100)
            local classes={}
            for _,layer in ipairs(profile.layers) do
                -- The passive rim is unique. Moving water follows
                -- independent side tracks on top of it.
                if layer.class~="rainfilm" or not layer.loop then
                    classes[layer.class]=(classes[layer.class] or 0)+1
                end
                if layer.contours then
                    assert(layer.mirrorX==player and layer.phases==layer.contours[shape].phases)
                    assert(layer.thaw==layer.contours[shape].thaw)
                    assert(layer.x==-12 and layer.y==14 and layer.width==256 and layer.height==128)
                end
            end
            for _,name in ipairs({"snow","sand","rainfilm","glaze","ice","icefringe"}) do
                assert(classes[name]==1,"missing or duplicate "..name)
            end
            assert(classes.snowfall and classes.rain and classes.sandstorm and classes.wind and classes.runoff)
        else
            assert(not profile.contour,"HD uses a separate dragon")
        end
        -- Measured 62-unit portrait on the 232 x 100 Classic canvas.
        local family=profile.variants[1]
        local frost=family[#family]
        local sx,sy=232/profile.width,100/profile.height
        assert(frost.glass and art.near(frost.width*sx,62) and art.near(frost.height*sy,62))
        assert(art.near((frost.x+frost.width/2)*sx,player and 76 or 158))
        assert(art.near((-frost.y+frost.height/2)*sy,player and 46 or 45))
        return profile.bbfSpec
    end
    check(native,"classic")
    check("Interface/TargetingFrame/UI-FocusFrame-Large.blp","classic")
    check(1234567,"classic")
    -- On clients returning numeric file IDs the reverse path lookup need
    -- not succeed. Hiding level text selects the native focus-frame rim.
    for id,style in pairs({[137026]="classic",[322906]="classic",[137015]="elite",
        [137021]="rare",[137020]="rareElite"}) do
        rim.fileID=id
        check(nil,style)
    end
    rim.fileID=9876543
    rim.path=root.."Original/UI-TargetingFrame-Elite"
    check("9876543","elite")
    rim.path=nil
    rim.fileID=nil
    check("322906","classic")
    check(root.."MoTextures/UI-TargetingFrame-NoLevel.png","classicHD")
    check(root.."MoTextures/UI-TargetingFrame-NoLevel-Retail.png","classicHDLarge")
    assert(check(root.."MoTextures/NoManas/UI-TargetingFrame-NoLevel-Retail-NoMana.png","classicHDLarge").noMana)
    for suffix,style in pairs({[""]="classic",["-Elite"]="elite",["-Rare"]="rare",["-Rare-Elite"]="rareElite"}) do
        local name="UI-TargetingFrame"..suffix
        local ornament=suffix~="" and style or nil
        assert(check(root.."Original/"..name..".png",style).ornament==ornament)
        assert(check(root..name.."-NoLevel.png",style).ornament==ornament)
        local large=check(root..name.."-Retail.png","classicBig")
        assert(large.big and large.ornament==ornament)
        assert(check(root.."NoManas/"..name.."-NoLevel-NoMana.png",style).noMana)
        assert(check(root.."NoManas/"..name.."-Big-NoMana.png","classicBig").noMana)
    end
    local file=root.."Original/UI-TargetingFrame.png"
    local spec=check(file,"classic")
    local function reject(region,field,value)
        local saved=region[field]
        region[field]=value
        assert(inspect()==false,field)
        region[field]=saved
    end
    reject(owner,"ClassicFrame",secret)
    if player then reject(owner,"state","vehicle") end
    reject(host,"visible",false)
    reject(host,"forbidden",true)
    reject(host,"scale",.8)
    reject(rim,"visible",false)
    reject(rim,"alpha",0)
    reject(rim,"opacity",0)
    reject(rim,"fileID",secret)
    reject(rim,"file","Interface/AddOns/Other/UI-TargetingFrame.png")
    reject(rim,"file","Interface/Vehicles/UI-Vehicle-Frame")
    reject(rim,"flip",true)
    reject(rim,"warp",1)
    reject(rim,"count",1)
    reject(rim,"x",rim.x+1)
    reject(rim,"w",232.25)
    rim.bbfPixelRounded,rim.w=true,232.25
    check(file,"classic")
    reject(rim,"w",232.75)
    rim.w=232

    -- WoW may expose just a handle for an addon PNG. Both Classic hosts
    -- keep a masked backing texture directly on the unit button.
    BBF={classicFramesBuilt=true}
    rim.file=nil
    assert(inspect()==false)
    host.Background=C.native(owner,"Texture",owner.x,owner.y,120,40)
    host.BackgroundMask=C.native(owner,"MaskTexture",owner.x,owner.y,120,40)
    host.Background.mask=host.BackgroundMask
    function host.Background:GetNumMaskTextures() return 1 end
    function host.Background:GetMaskTexture(index) assert(index==1); return self.mask end
    local opaque=check(nil,"classic")
    rim.fileID=9876543
    check(nil,"classic")
    reject(rim,"file","Interface/AddOns/Other/UI-TargetingFrame.png")
    reject(rim,"path","Interface/Vehicles/UI-Vehicle-Frame")
    reject(rim,"path",secret)
    rim.fileID=nil
    rim.bbfClassicHD="frame"
    check(nil,"classicHD")
    rim.bbfClassicHD=nil
    reject(rim,"fileID",secret)
    reject(rim,"file",secret)
    reject(rim,"file","Interface/AddOns/Other/UI-TargetingFrame.png")
    reject(rim,"atlas","Other")
    reject(rim,"flip",true)
    reject(rim,"x",rim.x+1)
    reject(host.Background,"mask",rim)
    reject(host.BackgroundMask,"parent",host)
    reject(container.FrameTexture,"alpha",1)
    reject(BBF,"classicFramesBuilt",false)
    C.combat=true
    assert(bbf.classicVisible(key,owner,container,opaque))
    rim.file=secret
    assert(not bbf.classicVisible(key,owner,container,opaque))
    rim.file=nil
    C.combat=false

    -- Login after BBF already drew a private PNG. BBF's classification
    -- includes self-targets and its player modes differ from Blizzard's.
    local mode,classification=1,"rare"
    BetterBlizzFramesDB={classicFrames=true,playerEliteFrame=true}
    function BBF.GetPlayerEliteMode() return mode end
    function BBF.GetUnitClassification(unit) assert(unit=="target"); return classification end
    for i,ornament in ipairs({"rare","rareElite","elite"}) do
        mode,classification=i,ornament:lower()
        assert(check(nil,ornament).ornament==ornament)
    end
    rim.fileID=9876543
    classification="worldboss"
    assert(check(nil,"elite").ornament=="elite")
    local bigKey=player and "BigPlayerHealthbar" or "IsBigHealthbarActive"
    local hideKey=player and "hideUnitFramePlayerMana" or "hideUnitFrameTargetMana"
    BBF[bigKey]=function() return true end
    BetterBlizzFramesDB[hideKey]=true
    local login=check(nil,"classicBig")
    assert(login.noMana and login.big and login.ornament=="elite")
    -- SetClassicTexture tags every HD rim as "frame", even on the large
    -- and mana-less sheets. A later readable assignment of the same sheet
    -- must not invalidate an opaque login bind in combat.
    rim.bbfClassicHD="frame"
    local largeHD=check(nil,"classicHDLarge")
    assert(largeHD.hd and largeHD.big and largeHD.noMana and not largeHD.ornament)
    rim.file=root.."MoTextures/NoManas/UI-TargetingFrame-NoLevel-Retail-NoMana.png"
    C.combat=true
    expectContour(largeHD,"classic")
    C.combat=false
    rim.file=nil
    if not player then
        -- ClassicBigTargetTexture uses the applied mirror, which can lag
        -- a settings change until the next health-bar refresh.
        local mirror={layout={big=true}}
        function BBF.GetHealthbarMirror(frame) assert(frame==owner);return mirror end
        assert(not check(nil,"classicHDLarge").noMana)
        mirror.layout={noMana=true}
        assert(check(nil,"classicHD").noMana)
        reject(mirror,"layout",secret)
        BBF.GetHealthbarMirror=nil
    end
    rim.bbfClassicHD=nil
    BBF[bigKey],BetterBlizzFramesDB[hideKey]=nil,nil
    if player then
        mode=6
    else
        BetterBlizzFramesDB.hideRareDragonTexture=true
    end
    assert(not check(nil,"classic").ornament)
    BetterBlizzFramesDB.hideRareDragonTexture=false
    BetterBlizzFramesDB.classicFramesHDElite=true
    assert(not check(nil,"classic").ornament)
    rim.bbfClassicHD="frame"
    assert(not check(nil,"classicHD").ornament)
    rim.bbfClassicHD=nil
    BetterBlizzFramesDB.classicFramesHDElite=false
    mode,classification=secret,secret
    assert(inspect()==false)
    mode,classification=3,"elite"

    -- A later assignment of the resolved file is more specific than the
    -- classification, even for nil handles and large health bars.
    rim.opaqueOnly=true
    rim:SetTexture(root.."UI-TargetingFrame-Rare-Elite-NoLevel-Retail.png")
    local large=check(nil,"classicBig")
    assert(large.ornament=="rareElite")
    rim.fileID=nil
    rim:SetTexture(root.."Original/UI-TargetingFrame-Rare.png")
    assert(check(nil,"rare").ornament=="rare")
    rim:SetColorTexture(1,1,1,1)
    assert(inspect()==false)
    rim:SetTexture("Interface/AddOns/Other/UI-TargetingFrame-Rare.png")
    assert(inspect()==false)
    rim:SetTexture(secret)
    assert(inspect()==false)
    rim:SetTexture(file)
    assert(not check(nil,"classic").ornament)
    C.combat=true
    rim:SetTexture(root.."Original/UI-TargetingFrame-Rare-Elite.png")
    expectContour(opaque,"rareElite")
    rim:SetTexture(file)
    expectContour(opaque,"classic")
    C.combat=false
    rim.opaqueOnly=false
    BetterBlizzFramesDB=nil
    BBF=nil
    assert(inspect()==false)
    rim.file=file

    -- A different dragon selects another prepared silhouette, without
    -- reading protected geometry or losing the rest of the effect.
    local decorated=check(root.."Original/UI-TargetingFrame-Rare-Elite.png","rareElite")
    local rect=rim.GetRect
    C.combat=true
    rim.GetRect=function() error("geometry read in combat") end
    expectContour(spec,"rareElite")
    expectContour(decorated,"rareElite")
    rim.file=root.."Original/UI-TargetingFrame-Rare.png"
    expectContour(decorated,"rare")
    rim.file=root.."NoManas/UI-TargetingFrame-Rare-NoLevel-NoMana.png"
    expectContour(decorated,"rare")
    rim.file=file
    expectContour(decorated,"classic")
    expectContour(spec,"classic")
    rim.opacity=0
    assert(not bbf.classicVisible(key,owner,container,spec))
    rim.opacity=1
    rim.parent=owner
    assert(not bbf.classicVisible(key,owner,container,spec))
    rim.parent=host
    rim.file=root.."UI-TargetingFrame-Retail.png"
    assert(not bbf.classicVisible(key,owner,container,spec))
    rim.file="Interface/Vehicles/UI-Vehicle-Frame"
    assert(not bbf.classicVisible(key,owner,container,spec))
    C.combat=false
    rim.GetRect,rim.file=rect,file
    assert(inspect())

    -- BBF.PlayerElite modes 4-7 and UpdateClassicHDElite paint a second
    -- texture above the no-level rim, with or without the HD base option.
    local holder,field=player and container or host,player and "PlayerElite" or "HDElite"
    local overlay=C.native(host,"Texture",0,0,1,1)
    holder[field]=overlay
    local boss=t.BossPortraitFrameTexture
    for _,method in ipairs({"GetNumPoints","GetPoint","GetNumMaskTextures","GetTextureFileID",
        "SetAlpha","SetShown","SetAtlas","SetPoint"}) do overlay[method]=boss[method] end
    local portrait=t.Portrait
    if not player then
        portrait.w,portrait.h,portrait.x,portrait.y=62,62,owner.x+62,owner.y-3
    end
    local prefix="UI-HUD-UnitFrame-Target-PortraitOn-Boss-"
    for _,case in ipairs({{"Rare-Silver","silver"},{"Gold","gold"},{"Gold-Winged","winged"}}) do
        local wing=case[2]=="winged"
        local w,h=wing and 107 or (player and 99 or 97.5),wing and 92 or (player and 103 or 102)
        local left=player and (wing and -6 or 3) or (wing and 134 or 133.5)
        local top=wing and 7 or 2
        overlay.w,overlay.h=w,h
        overlay.x,overlay.y=owner.x-116+left+w/2,owner.y+50-top-h/2
        overlay:SetAtlas(prefix..case[1])
        if player then overlay:SetPoint("TOPLEFT",host,"TOPLEFT",left,-top)
        else overlay:SetPoint("TOPRIGHT",portrait,"TOPRIGHT",wing and 32 or 22,wing and 15 or 20) end
        for _,path in ipairs({"UI-TargetingFrame-NoLevel.png","UI-TargetingFrame-NoLevel-Retail.png",
            "MoTextures/UI-TargetingFrame-NoLevel.png","MoTextures/UI-TargetingFrame-NoLevel-Retail.png"}) do
            rim.file=root..path
            local current=assert(inspect())
            assert(current.dragon==case[2] and not current.ornament,"missing "..key.." overlay on "..path)
            assert(art.near(current.dragonX*232,left+(player and 19 or -20)) and art.near(current.dragonY*100,top-8))
            assert(art.near(current.dragonW*232,w) and art.near(current.dragonH*100,h))
            local _,_,fitted=A.resolveWeatherProfile(key)
            assert(fitted and fitted.dragon==case[2] and fitted.width==232 and fitted.height==100)
            assert(bbf.classicVisible(key,owner,container,fitted.bbfSpec))
            local classes={}
            for _,row in ipairs(fitted.layers) do
                local texture=row.phases and row.phases[1]
                if texture and texture:find("BBFElite",1,true) then
                    assert(row.mirrorX==player and texture:find(case[2],1,true))
                    classes[row.class]=true
                end
            end
            assert(classes.snow and classes.ice and classes.sand and classes.rainfilm)
        end
    end
    reject(overlay,"points",{})
    reject(overlay,"x",overlay.x+2)
    reject(overlay,"parent",owner)
    reject(overlay,"mask",rim)
    reject(overlay,"atlas","Other")
    reject(overlay,"atlas",secret)
    reject(overlay,"GetTextureFileID",function() return 123 end)
    local active=assert(inspect())
    local getRect=overlay.GetRect
    C.combat=true
    overlay.GetRect=function() error("measured Classic HD dragon during combat") end
    assert(bbf.classicVisible(key,owner,container,active))
    overlay:SetAtlas(prefix.."Gold")
    assert(not bbf.classicVisible(key,owner,container,active))
    overlay:SetAtlas(prefix.."Gold-Winged")
    assert(bbf.classicVisible(key,owner,container,active))
    overlay:SetAlpha(0)
    assert(not bbf.classicVisible(key,owner,container,active))
    C.combat=false
    overlay.GetRect=getRect
    assert(not inspect().dragon)
    if not player then
        -- Pixel rounding changes the paint canvas, never the portrait anchor.
        rim.w,rim.h=232.25,99.75
        local rounded=assert(inspect())
        assert(bbf.classicDragonEnabled(rounded))
        local rare=bbf.classicOrnamentSpec(rounded,"silver")
        assert(art.near(rare.dragonX*rim.w,113.625) and art.near(rare.dragonY*rim.h,-6.125))
        assert(art.near(rare.dragonW*rim.w,97.5) and art.near(rare.dragonH*rim.h,102))
        rim.w,rim.h=232,100
        portrait.x=portrait.x+1
        assert(not bbf.classicDragonEnabled(assert(inspect())))
        portrait.x=portrait.x-1
        BBF={ClassicHDEliteActive=function() return false end}
        assert(not bbf.classicDragonEnabled(assert(inspect())))
        BBF.ClassicHDEliteActive=function() return secret end
        assert(not bbf.classicDragonEnabled(assert(inspect())))
        BBF=nil
        targetDragon=overlay
    end
    holder[field],rim.file=nil,file
end

local driver=A.profileRenderer
local views,targets={},{}
local make=A.newProfilePlayback
function A.newProfilePlayback(key)
    local v=make(key)
    views[key]=v
    if key=="target" then targets[#targets+1]=v end
    return v
end
local function checkPaint(key,shape)
    local view=assert(views[key],key)
    local snow=assert(view.classes.snow[1])
    assert(snow.phases[1]:find("BBF\\"..shape.."S02V01P1.tga",1,true))
    assert(snow.shown and snow.texture.path:find("BBF/"..shape.."S02V01P",1,true),snow.texture.path)
    assert((snow.texture.uv and snow.texture.uv[1] or 0)==(key=="player" and 1 or 0))
    assert(view.classes.sand[1].thaw[1]:find(shape.."D03",1,true))
    assert(view.classes.ice[1].phases[1]:find(shape.."I01",1,true))
end
local function active(key) return driver:isBound(key) and driver:visibleRegionCount(key)>0 end
local function update()
    C.event("PLAYER_TARGET_CHANGED")
    C.run(.5,60)
end
C.command("test night snow heavy")
update()
assert(active("player") and active("target"))
PlayerFrame.ClassicFrame.Texture:SetTexture(root.."Original/UI-TargetingFrame-Rare.png")
C.run(1,60)
checkPaint("player","rare")
checkPaint("target","classic")
C.unitTargetExists=false
TargetFrame:SetShown(false)
update()
assert(not active("target"))
local reads=stats.reads
local rim=TargetFrame.ClassicFrame.Texture
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.unitTargetExists=true
TargetFrame:SetShown(true)
rim:SetTexture(root.."Original/UI-TargetingFrame-Elite.png")
update()
assert(active("target"))
checkPaint("target","elite")
checkPaint("player","rare")
assert(driver:boundLayout("target")=="BetterBlizzFrames-Target-elite")
rim:SetTexture(root.."Original/UI-TargetingFrame-Rare.png")
update()
checkPaint("target","rare")
rim:SetTexture("Interface/AddOns/Other/UI-TargetingFrame.png")
update()
assert(not active("target") and active("player"))
rim:SetTexture(root.."Original/UI-TargetingFrame-Rare-Elite.png")
update()
assert(active("target") and stats.reads==reads)
checkPaint("target","rareElite")
rim:SetTexture(root.."Original/UI-TargetingFrame.png")
update()
assert(active("target") and stats.reads==reads)
checkPaint("target","classic")
rim:SetTexture(root.."Original/UI-TargetingFrame-Rare-Elite.png")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
update()
checkPaint("target","rareElite")
TargetFrame.spellbar:SetShown(true)
assert(select(8,A.resolveWeatherProfile("target")).icefringe=="hide")
TargetFrame.spellbar:SetShown(false)
assert(not select(8,A.resolveWeatherProfile("target")))
C.command("speed 0")
C.command("simulation 0")
local held=views.target.classes.snow[1].texture.path
C.run(2,30)
assert(held==views.target.classes.snow[1].texture.path)
A.setProfileClassEnabled("snow",false)
C.run(.5,30)
assert(not views.target.classes.snow[1].shown and not views.player.classes.snow[1].shown)
A.setProfileClassEnabled("snow",true)
C.command("speed 100")
C.command("simulation 100")
C.run(.5,120)
checkPaint("target","rareElite")
checkPaint("player","rare")
C.command("test day rain heavy")
update()
assert(active("player") and active("target"))
-- The first HD ornament can appear after the texture assignment. The BBF
-- completion callback must find it even without another target event.
BBF=classicAPI
rim:SetTexture(root.."MoTextures/UI-TargetingFrame-NoLevel.png")
C.run(.5,60)
local function dragonRain()
    for _,view in ipairs(targets) do
        for _,row in ipairs(view.classes.rainfilm or {}) do
            if row.shown and row.phases[1]:find("BBFElite",1,true) then return true end
        end
    end
    return false
end
assert(active("target") and not dragonRain())
-- BBF 2.2.6b UpdateClassicHDElite creates its texture on the first
-- classified target, then reuses that texture for every atlas and size.
-- A plain Classic base can also opt into the separate HD decoration.
local function combatDragons(file)
    local host=TargetFrame.ClassicFrame
    host.HDElite=nil
    rim:SetTexture(root..file)
    update()
    assert(active("target") and not dragonRain())
    C.combat=true
    C.event("PLAYER_REGEN_DISABLED")
    local count=0
    local function forbidden()
        count=count+1
        error("measured a Classic target during combat")
    end
    local rect,rimRect,dragonRect=host.GetRect,rim.GetRect,targetDragon.GetRect
    host.GetRect,rim.GetRect,targetDragon.GetRect=forbidden,forbidden,forbidden
    host.HDElite=targetDragon
    local function swap(suffix,name)
        local wing=name=="winged"
        local dx,dy=wing and 32 or 22,wing and 15 or 20
        local w,h=wing and 107 or 97.5,wing and 92 or 102
        targetDragon.w,targetDragon.h=w,h
        targetDragon.x,targetDragon.y=host.x+116-23+dx-w/2,host.y+50-22+dy-h/2
        targetDragon:SetAtlas("UI-HUD-UnitFrame-Target-PortraitOn-Boss-"..suffix)
        targetDragon:SetPoint("TOPRIGHT",t.Portrait,"TOPRIGHT",dx,dy)
        targetDragon:SetShown(true)
        BBF.UpdateClassicHDElite(TargetFrame)
        update()
        local view=assert(driver:boundPlayback("target"),"lost Classic target on "..suffix.." in combat")
        local seen=0
        for _,row in ipairs(view.classes.rainfilm) do
            local tex=row.texture
            if row.shown and tex.path:find("BBFElite/",1,true) then
                assert(tex.path:find("BBFElite/"..name,1,true),"wrong Classic dragon on "..suffix)
                local sx,sy=w/(wing and 110 or 100),h/(wing and 90 or 100)
                assert(art.near(tex.x,232-23+dx-w-20-8*sx) and art.near(tex.y,12*sy+dy-22+8)
                    and art.near(tex.w,128*sx) and art.near(tex.h,128*sy),"misaligned "..suffix)
                seen=seen+1
            end
        end
        assert(seen==1 and active("player"),"missing or duplicate "..suffix)
    end
    targetDragon.alpha=1
    swap("Rare-Silver","silver")
    swap("Gold","gold")
    swap("Gold-Winged","winged")
    targetDragon:SetShown(false)
    update()
    assert(active("target") and not dragonRain())
    swap("Rare-Silver","silver")
    targetDragon:SetAtlas("Unknown")
    update()
    assert(not active("target"),"foreign atlas borrowed Classic HD contacts")
    swap("Gold-Winged","winged")
    assert(count==0)
    host.GetRect,rim.GetRect,targetDragon.GetRect=rect,rimRect,dragonRect
    C.combat=false
    C.event("PLAYER_REGEN_ENABLED")
    update()
    assert(active("target") and dragonRain())
    host.HDElite=nil
    update()
end
combatDragons("MoTextures/UI-TargetingFrame-NoLevel.png")
classicAPI.ClassicHDEliteActive=function() return true end
combatDragons("UI-TargetingFrame-NoLevel.png")
classicAPI.ClassicHDEliteActive=nil
rim:SetTexture(root.."MoTextures/UI-TargetingFrame-NoLevel.png")
update()
targetDragon.alpha=1
TargetFrame.ClassicFrame.HDElite=targetDragon
BBF.UpdateClassicHDElite(TargetFrame)
C.run(.5,60)
assert(active("target") and dragonRain(),"missed late HD dragon")
-- The prepared plain HD panel must take over without moving the dragon.
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
targetDragon:SetShown(false)
C.run(.5,60)
assert(active("target") and active("player") and not dragonRain())
targetDragon:SetShown(true)
C.run(.5,60)
assert(active("target") and dragonRain())
targetDragon:SetShown(false)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.5,60)
assert(active("target") and not dragonRain())
-- A separate ornament can also sit on a non-HD rim. Preserve the active
-- bank of that rim through a temporary switch back to the overlay.
rim:SetTexture(root.."UI-TargetingFrame-NoLevel.png")
targetDragon:SetShown(true)
C.run(.5,60)
assert(dragonRain())
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
targetDragon:SetShown(false)
rim:SetTexture(root.."Original/UI-TargetingFrame-Rare.png")
C.run(.5,60)
assert(driver:boundLayout("target")=="BetterBlizzFrames-Target-rare")
targetDragon:SetShown(true)
rim:SetTexture(root.."UI-TargetingFrame-NoLevel.png")
C.run(.5,60)
assert(dragonRain())
targetDragon:SetShown(false)
C.run(.5,60)
assert(driver:boundLayout("target")=="BetterBlizzFrames-Target-classic" and not dragonRain())
for _,view in ipairs(targets) do
    for _,row in ipairs(view.classes.rainfilm or {}) do
        if row.shown then assert(not row.phases[1]:find("rare",1,true)) end
    end
end
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
assert(stats.scans==0)
print("BBF Classic, HD and dragon variants follow the two visible cropped rims.")
