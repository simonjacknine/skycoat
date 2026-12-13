local C = dofile("tests/client.lua")
local units = dofile("tests/unit_fixture.lua")(C)
local owner = units.target
local container = owner.TargetFrameContainer
local art, dragon = container.FrameTexture, container.BossPortraitFrameTexture
local portrait, mask = container.Portrait, container.PortraitMask
local normal = "UI-HUD-UnitFrame-Target-PortraitOn"
local classic = normal.."-C60"
local rare = "UI-HUD-UnitFrame-Target-Rare-PortraitOn"
local silver = "-Boss-Rare-Silver-Winged"
local metadata,counts=dofile("tests/target_frame_fixture.lua")(units)
SkycoatDB={minimap=false,tracker=false,player=false,target=true,actionbar=false,xp=false,next=false,nextbar=false}
local A = C.load()
assert(not (A.resolveEdges or A.unitEdges or A.actionEdges),
    "the packaged profile path must load independently of the retired contour modules")
assert(A.weatherTargets.target, "target still runs procedural layout without a registered palette")
local function register(id,width,height)
    A.registerWeatherProfile("target",id,{width=width,height=height,layers={{class="snow",
        point="TOP",relativePoint="TOP",x=0,y=0,width=32,height=8,
        phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"}}}})
end
local function layout() return select(6,A.resolveWeatherProfile("target")) end
assert(not layout() and counts.reads==0 and counts.scans==0)
register(classic,194,68)
local parent, anchor, _, width, height, id = A.resolveWeatherProfile("target")
assert(parent==container and anchor==art and width==194 and height==68 and id==classic,
    "the unsuffixed atlas on the C60 sheet needs its own normal layout")
C.command("test night snow heavy")
C.run(.3,60)
assert(A.profileRenderer:isBound("target") and A.runtime.edges==nil)
dragon:SetShown(true)
C.run(.3,60)
assert(not A.profileRenderer:isBound("target"), "an elite cannot reuse the normal target palette")
register(classic.."-Boss-Gold",194,68)
assert(layout()==classic.."-Boss-Gold")
local function ornament(suffix,w,h,x,y)
    dragon.w,dragon.h = w,h
    dragon.x,dragon.y = owner.x+116+x-w/2,owner.y+50+y-h/2
    dragon:SetPoint("TOPRIGHT",container,"TOPRIGHT",x,y)
    dragon:SetAtlas(normal..suffix)
end
ornament("-Boss-Gold-Winged",110,90,11,-4)
assert(not layout())
register(classic.."-Boss-Gold-Winged",194,68)
assert(layout()==classic.."-Boss-Gold-Winged")
register(rare..silver,192,67)
art.w,art.h=192,67
art:SetAtlas(rare)
ornament(silver,110,89,8,-7)
assert(layout()==rare..silver)
art:SetAtlas(normal)
metadata[normal]={width=192,height=67,file=4631591}
dragon:SetShown(false)
assert(not layout())
register(normal,192,67)
assert(layout()==normal and counts.scans==0)
C.run(.3,60)
local previousReads=counts.reads
for i=1,20 do
    units.move("target",430+i,710)
    art:SetAlpha(.4+i/100)
    C.event("UNIT_AURA","target")
    C.event("UNIT_PORTRAIT_UPDATE","target")
    C.event("UNIT_CLASSIFICATION_CHANGED","player")
    C.advance(.05)
end
assert(previousReads==counts.reads and counts.scans==0,"following the target and fading visible art must not poll geometry")
art:SetAlpha(0)
C.run(.3,60)
assert(not A.profileRenderer:isBound("target"))
art:SetAlpha(1)
art:AddMaskTexture(mask)
C.run(.3,60)
assert(not A.profileRenderer:isBound("target"))
art:RemoveMaskTexture(mask)
C.run(.3,60)
assert(A.profileRenderer:isBound("target"))
local secret={}
issecretvalue=function(v) return rawequal(v,secret) end
local function reject(object,field,value)
    local old=object[field]
    object[field]=value
    assert(not layout(),"unsafe stock target accepted "..field)
    object[field]=old
    assert(layout()==normal)
end
reject(owner,"unit",secret)
reject(owner,"visible",false)
reject(container,"parent",UIParent)
reject(container,"points",{{"TOPLEFT",UIParent,"TOPLEFT",0,0},{"BOTTOMRIGHT",owner,"BOTTOMRIGHT",0,0}})
container.Flash.visible=true
assert(layout()==normal,"the combat flash does not replace the target artwork")
container.Flash.visible=false
reject(mask,"atlas","OtherMask")
reject(mask,"x",mask.x+3)
reject(portrait,"mask",art)
reject(portrait,"w",64)
reject(art,"w",191)
reject(art,"stretch",1)
reject(art,"rotation",1)
reject(art,"uv",{1,0,1,1,0,0,0,1})
reject(art,"GetTextureFileID",function() return secret end)
reject(art,"GetRect",function() return secret,0,192,67 end)
reject(art,"IsAnchoringSecret",function() return true end)
reject(art,"points",{{"CENTER",UIParent,"CENTER",0,0}})
reject(metadata[normal],"file",99999)
reject(C,"unitTargetExists",secret)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local before=counts.reads
art:SetAtlas("Unknown")
assert(not A.profileRenderer:isBound("target") and not layout() and counts.reads==before,
    "a target art switch under lockdown must retire playback without inspecting protected geometry")
C.combat=false
art:SetAtlas(normal)
C.event("PLAYER_REGEN_ENABLED")
C.run(.3,60)
assert(A.profileRenderer:isBound("target") and counts.scans==0)
C.unitTargetExists=false
C.event("PLAYER_TARGET_CHANGED")
C.run(.3,60)
assert(not A.profileRenderer:isBound("target"),"clearing the target must retire its palette")
owner:SetShown(false)
C.run(.25,60)
local parked=counts.reads
assert(not A.profileRenderer:hasSubscribers())
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.unitTargetExists=true
owner:SetShown(true)
C.event("PLAYER_TARGET_CHANGED")
C.run(.3,60)
assert(A.profileRenderer:isBound("target") and counts.reads==parked,"pick up the first combat target without a layout pass")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.3,60)
dragon.visible=true
C.event("UNIT_CLASSIFICATION_CHANGED","target")
C.run(.3,60)
assert(not A.profileRenderer:isBound("target"),"classification changes must recheck the displayed ornament")
print("Prepared target distinguishes the native base, circle mask and three Camelot ornaments.")
