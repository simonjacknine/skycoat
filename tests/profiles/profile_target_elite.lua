-- Real C60 palettes, the same weather scene throughout each target swap.
local matrix=dofile("tests/helpers/weather_visibility.lua")
local C,A,_,counts=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local driver=A.profileRenderer
local host=TargetFrame.TargetFrameContainer
local dragon=host.BossPortraitFrameTexture
local atlas="UI-HUD-UnitFrame-Target-PortraitOn"
local base=atlas.."-C60"
local gold,winged="-Boss-Gold","-Boss-Gold-Winged"

local rare,silver="UI-HUD-UnitFrame-Target-Rare-PortraitOn","-Boss-Rare-Silver-Winged"
local rim=host.FrameTexture

local function selectTarget(suffix,rareBoss)
    local isRare=rareBoss or suffix==silver
    if suffix~=nil then
        rim.w,rim.h=isRare and 192 or 194,isRare and 67 or 68
        rim:SetAtlas(isRare and rare or atlas)
    end
    C.unitTargetExists=suffix~=nil
    if suffix and suffix~="" then
        local wing=suffix==winged
        local dx,dy=wing and 11 or 0,wing and -4 or 1
        dragon.w,dragon.h=wing and 110 or 100,wing and 90 or 100
        if suffix==silver then dx,dy,dragon.w,dragon.h=8,-7,110,89 end
        dragon.x,dragon.y=host.x+116+dx-dragon.w/2,host.y+50+dy-dragon.h/2
        dragon:SetPoint("TOPRIGHT",host,"TOPRIGHT",dx,dy)
        dragon:SetAtlas(atlas..suffix)
    end
    dragon:SetShown(suffix~=nil and suffix~="")
    C.event("PLAYER_TARGET_CHANGED")
    C.event("UNIT_CLASSIFICATION_CHANGED","target")
    C.run(.5,30)
    assert(driver:boundLayout("target")==(suffix and (isRare and rare or base)..suffix),suffix or "clear")
    local panels=0
    for _,panel in ipairs(C.frames) do
        if panel.parent==host then
            assert(not panel.mouse and not panel.wheel)
            for _,tex in ipairs(panel.textures) do
                if tex.shown and tex.path then
                    panels=panels+1
                    break
                end
            end
        end
    end
    assert(panels==(suffix and 1 or 0),"stale or duplicate target overlay")
end

local function elite(suffix,rareBoss)
    selectTarget(suffix,rareBoss)
    local view=driver:boundPlayback("target")
    local prefix=rareBoss and "rareWinged" or suffix==gold and "gold" or suffix==silver and "silver" or "winged"
    assert(matrix.visible(A,"target","snow"))
    local row=view.classes.snow[1]
    assert(row.texture.path:find("Elite/"..prefix.."S02",1,true))
    assert(row.texture.x==-12 and row.texture.y==32 and row.texture.w==256 and row.texture.h==128)
    assert(#view.classes.snow==1 and not view.classes.snowslide,"plain portrait snow remained")
    assert(dragon:IsShown() and dragon:GetAtlas()==atlas..suffix)
end

C.command("test night snow heavy")
C.command("temperature cold")
C.run(10,30)
selectTarget("")
local cover=A.runtime.sim.coverSeed
local plain=driver:boundPlayback("target").frame
local function textureCount()
    local n=0
    for _,panel in ipairs(C.frames) do
        if panel.parent==host then n=n+#panel.textures end
    end
    return n
end
local capacity=textureCount()
for i=1,3 do
    elite(gold)
    assert(driver:boundPlayback("target").frame~=plain,"rebuilt a prepared panel on a normal-to-elite swap")
    selectTarget("")
    assert(driver:boundPlayback("target").frame==plain and textureCount()==capacity)
    assert(matrix.visible(A,"target","snow") and A.runtime.sim.coverSeed==cover)
end
local points=0
for _,frame in ipairs(C.frames) do
    if frame.parent==host then
        for _,texture in ipairs(frame.textures) do
            local setPoint=texture.SetPoint
            function texture:SetPoint(...) points=points+1; return setPoint(self,...) end
        end
    end
end
elite(silver)
local panel=driver:boundPlayback("target").frame
assert(panel.anchor==rim and panel.point=="CENTER" and panel.w==194 and panel.h==68)
elite(winged,true)
selectTarget("")
assert(points==0,"reanchored textures when switching native contours")
elite(silver)
TargetFrame:SetShown(false)
selectTarget(nil)
-- A dormant target may be the only preflight opportunity before lockdown.
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local before=counts.reads
TargetFrame:SetShown(true)
local file=dragon.GetTextureFileID
function dragon:GetTextureFileID() return nil end
elite(winged)
elite(silver)
assert(driver:boundPlayback("target").frame~=plain)
rim.parent=UIParent
C.event("PLAYER_TARGET_CHANGED")
assert(not driver:isBound("target"),"detached rare base accepted")
rim.parent=host
host.Portrait.mask=nil
C.event("PLAYER_TARGET_CHANGED")
assert(not driver:isBound("target"),"unmasked rare portrait accepted")
host.Portrait.mask=host.PortraitMask
local getFile=rim.GetTextureFileID
function rim:GetTextureFileID() return 4642466 end
elite(silver)
function rim:GetTextureFileID() return 8036204 end
C.event("PLAYER_TARGET_CHANGED")
assert(not driver:isBound("target"),"foreign rare base sheet accepted")
rim.GetTextureFileID=getFile
rim:SetAtlas(atlas)
C.event("PLAYER_TARGET_CHANGED")
assert(not driver:isBound("target"),"silver on a plain base")
rim:SetAtlas(rare)
dragon:SetShown(false)
C.event("PLAYER_TARGET_CHANGED")
assert(not driver:isBound("target"),"incomplete rare target kept a contact bank")
dragon:SetShown(true)
dragon:SetAtlas(atlas..gold)
C.event("PLAYER_TARGET_CHANGED")
assert(not driver:isBound("target"),"plain gold on a rare base")
elite(winged,true)
elite(winged)
elite(silver)
selectTarget("")
assert(textureCount()==capacity)
function dragon:GetTextureFileID() return 0 end
elite(gold)
function dragon:GetTextureFileID() return 99999 end
C.event("UNIT_CLASSIFICATION_CHANGED","target")
assert(not driver:isBound("target"),"foreign sheet accepted during combat")
dragon.GetTextureFileID=file
dragon.parent=UIParent
C.event("PLAYER_TARGET_CHANGED")
assert(not driver:isBound("target"),"detached dragon accepted during combat")
dragon.parent=host
elite(gold)
TargetFrame.spellbar:SetShown(true)
selectTarget("")
assert(driver:boundPlayback("target").blocked.icefringe=="compact")
TargetFrame.spellbar:SetShown(false)
elite(gold)
selectTarget(nil)
elite(silver)
assert(counts.reads==before and counts.scans==0)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.5,30)
-- The slot already showed silver in combat. Once resolved again, its
-- lower-edge observer must follow that profile even without a repaint.
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
TargetFrame.spellbar:SetShown(true)
assert(driver:boundPlayback("target").blocked.icefringe=="compact")
TargetFrame.spellbar:SetShown(false)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
for _,suffix in ipairs({gold,winged,silver,"rareBoss"}) do
    if suffix=="rareBoss" then selectTarget(winged,true) else selectTarget(suffix) end
    matrix.check(C,A,{target="full"})
end
-- A valid atlas at an unmeasured position is still custom artwork.
dragon:SetPoint("TOPRIGHT",host,"TOPRIGHT",3,1)
C.run(.5,30)
assert(not driver:isBound("target"))
