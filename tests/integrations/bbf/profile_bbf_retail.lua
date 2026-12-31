-- BetterBlizzFrames Forever 2.2.5. Retail sheet crops, standalone art,
-- prepatch replacements and the symmetric player use the stock container.
local C,A,t,_,stats=dofile("tests/fixtures/bbf_fixture.lua")(true)
local bbf,art=C.addons.Skycoat_BetterBlizzFrames.bbf,A.profileArtwork
local media="Interface\\AddOns\\BetterBlizzFrames\\media\\"
local retail,prepatch=media.."retailTextures\\",media.."prepatchTextures\\"
local secret={}
local hiddenShadow=false
BBF={RetailNoShadowOn=function() return hiddenShadow end}
issecretvalue=function(value) return rawequal(value,secret) end
local driver=A.profileRenderer
local function active(key) return driver:isBound(key) and driver:visibleRegionCount(key)>0 end
local function refresh(event)
    C.event(event or "PLAYER_TARGET_CHANGED")
    C.run(.5,60)
end
C.command("test night snow heavy")

for _,key in ipairs({"player","target"}) do
    local player=key=="player"
    local owner=player and PlayerFrame or TargetFrame
    local container=player and owner.PlayerFrameContainer or t
    local rim=container.FrameTexture
    local portrait=player and container.PlayerPortrait or container.Portrait
    local mask=player and container.PlayerPortraitMask or container.PortraitMask
    local prefix=player and "Player" or "Target"
    local name=prefix.."-PortraitOn"
    local begin,watch,visible=art.observer(key,{player and "UI-HUD-UnitFrame-Player-PortraitOn"
        or "UI-HUD-UnitFrame-Target-PortraitOn-C60"})
    local function inspect()
        assert(begin())
        return bbf.retail(key,owner,container,watch,visible)
    end
    local function check(style)
        local spec=assert(inspect(),key.." "..style)
        assert(spec.style==style and spec.parent==container and spec.anchor==rim)
        assert(spec.width==rim.w and spec.height==rim.h)
        assert(bbf.retailVisible(key,owner,container,spec))
        local parent,anchor,profile,w,h=A.resolveWeatherProfile(key)
        assert(parent==container and anchor==rim and profile and w==rim.w and h==rim.h,key.." "..style)
        return spec
    end
    local function reject(region,field,value)
        local saved=region[field]
        region[field]=value
        assert(inspect()==false,field)
        region[field]=saved
    end
    local function combatSwap(spec,path,expected)
        local file,uv,reads=rim.file,rim.uv,stats.reads
        C.combat=true
        rim.file,rim.uv=path,nil
        if spec.mirrored then rim:SetTexCoord(1,0,0,1) end
        assert(bbf.retailVisible(key,owner,container,spec)==expected,spec.retailArt.." -> "..path)
        assert(stats.reads==reads)
        rim.file,rim.uv=file,uv
        C.combat=false
    end
    assert(inspect()==nil)
    if player then
        rim.GetTexture,rim.GetVertexOffset=t.FrameTexture.GetTexture,t.FrameTexture.GetVertexOffset
        rim.GetNumMaskTextures,rim.SetTexCoord=t.FrameTexture.GetNumMaskTextures,t.FrameTexture.SetTexCoord
        rim:SetTexCoord(.0004882812,.1938476562,.1669921875,.3056640625)
        mask.GetTexture=rim.GetTexture
        mask.atlas,mask.file=nil,retail.."base\\Player-PortraitMask.png"
        mask.x,mask.y,mask.w,mask.h=rim.x,rim.y,rim.w,rim.h
    else
        rim.w,rim.h=192,67
        rim:SetTexCoord(.0004882812,.1879882812,.4404296875,.5712890625)
    end
    -- Both Studio exports draw file 4642466 at effective scale .64.
    -- SetTexture can run before BBF has populated bbfRetailArt.
    owner.scale=.64
    rim.atlas,rim.file,rim.bbfRetailUnit,rim.bbfRetailAlwaysSize=nil,4642466,key,true
    assert(check("retail").retailArt==name)
    rim.bbfRetailArt=name
    local spec=check("retail")
    -- BBF switches the divider inside the same outer rails when hiding mana.
    combatSwap(spec,retail..prefix.."-NoMana.png",true)
    combatSwap(spec,retail..prefix.."-BigHealthbar.png",false)
    if player then
        reject(owner,"state","vehicle")
        -- BBF rounds the rim only, its all-points mask can stay logical.
        rim.bbfPixelRounded,rim.w=true,198.42
        check("retail")
        reject(rim,"w",198.62)
        rim.w=198
        mask.bbfRetailMask,mask.file=true,nil
        check("retail")
        mask.file=9000001
        check("retail")
        reject(mask,"file",secret)
        reject(mask,"bbfRetailMask",nil)
        reject(mask,"GetTextureFilePath",function() return "Interface\\CharacterFrame\\OtherMask.blp" end)
        mask.file=retail.."base\\Player-PortraitMask.png"
    end
    reject(rim,"uv",nil)
    reject(rim,"file",4642465)
    reject(rim,"bbfRetailArt",secret)
    reject(rim,"bbfRetailFlip",true)
    reject(rim,"x",rim.x+2)
    reject(rim,"stretch",1)
    reject(rim,"alpha",0)
    reject(rim,"mask",mask)
    reject(portrait,"mask",rim)
    reject(portrait,"visible",false)
    reject(mask,"w",mask.w+1)
    reject(container,"forbidden",true)
    local host=C.native(container,"Frame",container.x,container.y,232,100)
    portrait.parent=host
    assert(inspect()==false)
    owner.bbfBigDebuff=C.native(host,"Frame",portrait.x,portrait.y,60,60)
    check("retail")
    reject(host,"visible",false)
    reject(host,"scale",.8)
    local reads=stats.reads
    C.combat=true
    assert(bbf.retailVisible(key,owner,container,spec))
    local prior=portrait.GetVertexColor
    portrait.GetVertexColor=function() return 1,1,1,0 end
    assert(not bbf.retailVisible(key,owner,container,spec),"unpainted portrait in combat")
    portrait.GetVertexColor=prior
    rim.file=secret
    assert(not bbf.retailVisible(key,owner,container,spec))
    if not player then
        -- BBF's classification marker can still contain the previous name.
        rim.file=4642466
        rim:SetTexCoord(.0004882812,.1879882812,.5732421875,.7041015625)
        assert(bbf.retailVisible(key,owner,container,spec))
        rim.bbfRetailArt="Target-MinusMob-PortraitOn"
        rim:SetTexCoord(.0004882812,.1879882812,.3076171875,.4384765625)
        assert(not bbf.retailVisible(key,owner,container,spec))
        rim.bbfRetailArt=name
    end
    assert(stats.reads==reads)
    C.combat=false

    rim.uv,rim.file=nil,retail.."noShadow\\"..name..".png"
    local noShadow=check("retail")
    assert(noShadow.noShadow and not bbf.retailVisible(key,owner,container,spec))
    combatSwap(noShadow,retail.."noShadow\\"..prefix.."-NoMana.png",true)
    combatSwap(noShadow,retail..prefix.."-NoMana.png",false)
    local path=rim.file
    rim.file,rim.bbfRetailWhole=9000002,true
    assert(check("retail").noShadow)
    reject(rim,"bbfRetailAlwaysSize",nil)
    rim.file=path
    local _,_,fitted=A.resolveWeatherProfile(key)
    local wet={}
    for _,layer in ipairs(fitted.layers) do
        if layer.class=="rainfilm" and layer.width>100 then wet[#wet+1]=-layer.y+layer.height/2 end
    end
    assert(art.near(wet[1],player and 25 or 22.5) and art.near(wet[2],player and 59.5 or 56.5))
    reject(rim,"file","Interface\\AddOns\\Other\\"..name..".png")
    rim.bbfRetailArt,rim.file=nil,prepatch..name..".png"
    if player then
        reject(mask,"file",retail.."base\\Player-PortraitMask.png")
        mask.file=prepatch.."base\\Player-PortraitMask.png"
    end
    check("prepatch")
    refresh("UI_SCALE_CHANGED")
    assert(active(key) and driver:boundLayout(key)=="BetterBlizzFrames-"..prefix.."-prepatch")
    rim.bbfRetailPrepatch=true
    -- SetRetailArt and OnSetTexture both keep the base name for noShadow
    -- replacements. With an opaque file handle only the option distinguishes them.
    hiddenShadow=true
    assert(not check("prepatch").noShadow,"visible file path takes precedence")
    rim.bbfRetailArt,rim.file=name,9000003
    local opaque=check("prepatch")
    assert(opaque.noShadow,"noShadow prepatch sheet")
    hiddenShadow=false
    assert(not bbf.retailVisible(key,owner,container,opaque))
    rim.bbfRetailArt=nil
    for _,suffix in ipairs({"-NoMana","-BigHealthbar","-BigHealthbar-NoMana","-BigHealthbar-Reduced","-BigHealthbar-Reduced-NoMana"}) do
        rim.bbfRetailFile=prefix..suffix
        rim.file=prepatch..rim.bbfRetailFile..".png"
        local variant=check("prepatch")
        local big=suffix:find("Reduced") and "big" or suffix:find("BigHealthbar") and "xl" or nil
        assert(variant.big==big and variant.noMana==(suffix:find("NoMana") and true or nil))
        local other=variant.noMana and suffix:gsub("%-NoMana$","") or suffix.."-NoMana"
        combatSwap(variant,prepatch..prefix..(other=="" and "-PortraitOn" or other)..".png",true)
        combatSwap(variant,prepatch..prefix..(big=="big" and "-BigHealthbar" or "-BigHealthbar-Reduced")..".png",false)
        rim.file=nil
        assert(check("prepatch").retailArt==rim.bbfRetailFile)
        rim.file=9000003
        assert(check("prepatch").retailArt==rim.bbfRetailFile)
        hiddenShadow=true
        assert(check("prepatch").noShadow==(big~="xl"),"noShadow prepatch "..suffix)
        hiddenShadow=false
        reject(rim,"file",secret)
        rim.file="Interface\\AddOns\\Other\\"..rim.bbfRetailFile..".png"
        assert(not inspect() and not bbf.retailVisible(key,owner,container,variant))
    end
    rim.bbfRetailFile,rim.bbfRetailArt,rim.bbfRetailPrepatch=nil,"Target-PortraitOn",nil
    rim.file=4642466
    if player then
        rim.bbfRetailFlip=true
        rim.w,rim.h=192,67
        rim:SetTexCoord(.1879882812,.0004882812,.4404296875,.5712890625)
        mask.atlas,mask.file="CircleMask",nil
        mask.x,mask.y,mask.w,mask.h=container.x-61,container.y+2,56,56
        portrait.x,portrait.y,portrait.w,portrait.h=container.x-60.75,container.y+2.75,58.5,58.5
        local mirrored=check("retail")
        assert(mirrored.mirrored)
        combatSwap(mirrored,retail.."Target-NoMana.png",true)
    else
        rim:SetTexCoord(.0004882812,.1879882812,.4404296875,.5712890625)
        local dragon=container.BossPortraitFrameTexture
        dragon.visible,dragon.atlas=true,"UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold"
        assert(check("retail").ornament=="elite")
        dragon.bbfSelfElite=true
        assert(check("retail").dragon=="gold")
        assert(select(3,A.resolveWeatherProfile(key)).dragon=="gold")
        dragon.bbfSelfElite=nil
        check("retail")
        C.command("test day rain heavy")
        refresh()
        local painted=false
        for _,row in ipairs(assert(driver:boundPlayback(key)).classes.rainfilm) do
            local path=row.shown and row.texture.shown and row.texture.path
            if path and path:find("BBFElite/goldR03",1,true) then painted=true end
        end
        assert(painted,"Retail NPC lost the visible gold dragon film after a self-target")
        dragon.alpha=0
        assert(not check("retail").ornament)
    end
end

refresh("UI_SCALE_CHANGED")
assert(active("player") and active("target"))
local reads=stats.reads
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
t.BossPortraitFrameTexture:SetAlpha(1)
refresh()
assert(active("target"))
t.FrameTexture:SetTexture(retail.."Target-NoMana.png")
t.FrameTexture:SetTexCoord(0,1,0,1)
refresh()
assert(active("target"),"changing the mana divider must keep the prepared target in combat")
t.FrameTexture:SetTexCoord(.0004882812,.1879882812,.4404296875,.5712890625)
t.FrameTexture:SetTexture("Interface/AddOns/Other/Target-PortraitOn.png")
refresh()
assert(not active("target") and active("player"))
t.FrameTexture:SetTexture(4642466)
refresh()
assert(active("target") and stats.reads==reads)
C.combat=false
t.BossPortraitFrameTexture:SetShown(false)
t.FrameTexture.bbfRetailArt="Target-MinusMob-PortraitOn"
t.FrameTexture:SetTexCoord(.0004882812,.1879882812,.3076171875,.4384765625)
refresh("PLAYER_REGEN_ENABLED")
C.command("test day rain heavy")
refresh()
assert(active("target") and active("player"))
assert(stats.scans==0)
print("BBF Retail and Prepatch match the visible player and target artwork.")
