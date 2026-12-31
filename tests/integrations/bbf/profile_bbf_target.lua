local C,A,t,layout,stats,units=dofile("tests/fixtures/bbf_fixture.lua")(true)
local rim,portrait,mask=t.FrameTexture,t.Portrait,t.PortraitMask
local function resolve() return A.resolveWeatherProfile("target") end
local _,_,stock,_,_,nativeID=resolve()
layout("sheet")
local parent,anchor,profile,w,h,id=resolve()
assert(parent==t and anchor==rim and w==198 and h==71,"BBF mirrored atlas with inherited circular mask")
assert(id~=nativeID and profile~=stock,"the two target layouts need independent placement")
assert(profile.targetFoot and profile.atContainerLevel)
local function valid()
    assert(select(3,resolve())==profile,"matching target must reuse its prepared palette")
end
local function reject(region,field,value)
    local old=region[field]
    region[field]=value
    assert(not resolve(),"accepted incompatible target "..field)
    region[field]=old
    valid()
end
local secret={}
issecretvalue=function(v) return rawequal(v,secret) end
reject(rim,"bbfPlayerArt",nil)
reject(rim,"bbfPlayerArt",secret)
reject(rim,"file",654321)
reject(rim,"GetTextureFileID",function() return secret end)
local fileID=rim.GetTextureFileID
rim.GetTextureFileID=function() return 0 end
valid() -- GetTexture alone returned the numeric file.
rim.GetTextureFileID=fileID
reject(rim,"uv",{.125,.25,.125,.5,.625,.25,.625,.5})
reject(rim,"uv",{1,0,1,1,0,0,0,1})
reject(rim,"rotation",.25)
reject(rim,"stretch",1)
reject(rim,"mask",mask)
reject(rim,"scale",.9)
reject(rim,"points",{{"CENTER",t,"CENTER",0,0}})
reject(rim,"x",rim.x+1)
reject(rim,"w",198.5)
reject(t,"x",t.x+1)
reject(t,"points",{})
reject(TargetFrame,"w",234)
local boss=t.BossPortraitFrameTexture
boss.visible=true
local plain=profile
profile=assert(select(3,resolve()))
assert(profile~=plain and profile.dragon=="gold","unmarked gold NPC on a mirrored BBF sheet")
reject(boss,"bbfSelfElite",secret)
reject(boss,"parent",UIParent)
reject(boss,"uv",{1,0,1,1,0,0,0,1})
boss.visible,profile=false,plain
valid()
reject(portrait,"visible",false)
reject(portrait,"mask",nil)
reject(portrait,"w",58)
reject(portrait,"x",portrait.x+1)
reject(portrait,"points",{{"TOPRIGHT",t,"TOPRIGHT",-26,-19}})
reject(mask,"w",61)
reject(mask,"y",mask.y+1)
reject(mask,"visible",false)
reject(mask,"atlas","OtherMask")
reject(mask,"points",{{"CENTER",t,"CENTER",0,0}})
local sheet=C_Texture.GetAtlasInfo("UI-HUD-UnitFrame-Player-PortraitOn")
reject(sheet,"leftTexCoord",secret)
reject(sheet,"width",192)
sheet.file,sheet.filename=nil,"Interface/HUD/Player.blp"
rim:SetTexture("interface/hud/player.blp")
valid()
sheet.file,sheet.filename=123456,nil
rim:SetTexture(123456)
units.scale("target",.75)
rim.w=198.45
assert(select(4,resolve())==198.45,"accept rounding at inherited scale")
reject(rim,"bbfPixelRounded",nil)
reject(rim,"w",198.55)
layout("sheet",true)
assert(not resolve(),"inactive PTR mask must not authorize the mirrored layout")
layout("sheet")
valid()
reject(mask,"w",57)
layout("-NoMana")
valid()
local standard=profile
for _,suffix in ipairs({"-BigHealthbar","-BigHealthbar-NoMana"}) do
    layout(suffix)
    local _,_,fitted,_,_,xlID=resolve()
    assert(fitted and fitted~=standard and xlID==id.."-xl","XL health has no inner name rail")
    if profile==standard then profile=fitted end
    valid()
end
local getTexture=rim.GetTexture
rim.GetTexture=function() return nil end
rim.GetTextureFilePath=function(self) return self.file end
valid()
rim.GetTexture,rim.GetTextureFilePath=getTexture,nil
reject(rim,"file","Interface\\AddOns\\Other\\Player-PortraitOn-BigHealthbar.png")
reject(rim,"file",nil)
reject(rim,"uv",{0,0,0,1,1,0,1,1})
for _,suffix in ipairs({"-BigHealthbar-Reduced","-BigHealthbar-Reduced-NoMana","-NoNameBg","-NoNameBg-NoMana"}) do
    layout(suffix)
    local _,_,lowered,_,_,loweredID=resolve()
    assert(lowered and lowered~=profile and loweredID~=id,"a changed upper rail needs its own fit: "..suffix)
end
layout("-Unknown")
assert(not resolve(),"unknown BBF art")
layout("stock")
assert(select(3,resolve())==stock and select(6,resolve())==nativeID)
rim.w=194.25
assert(not resolve(),"unmarked native target keeps strict dimensions")
rim.bbfPixelRounded=true
assert(select(3,resolve())==stock,"BBF rounds the native target rim as well")
assert(stats.scans==0)
print("BBF target validates the mirrored sheet, known files, portrait masks and actual geometry.")
