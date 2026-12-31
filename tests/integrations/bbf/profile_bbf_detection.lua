-- The client can expose local PNGs by path, by handle, or with no name.
-- Layout changes may finish after the texture setters have fired.
local playerSuffix,mirror
local root="Interface/AddOns/BetterBlizzFrames/media/foreverTextures/Player-PortraitOn"
BBF={
    BigPlayerHealthbar=function() return playerSuffix:find("BigHealthbar")~=nil end,
    PlayerManaHiddenArt=function() return playerSuffix=="-NoMana" end,
    GetPlayerFrameArtTexture=function() return root..playerSuffix..".png" end,
    GetHealthbarMirror=function(owner) assert(owner==TargetFrame);return mirror end,
    UpdateBigHealthbars=function(suffix,layout) playerSuffix,mirror=suffix,{layout=layout} end,
}
local C,A,t,layout,stats=dofile("tests/fixtures/bbf_fixture.lua")(true)
local p=PlayerFrame.PlayerFrameContainer.FrameTexture
local r,boss=t.FrameTexture,t.BossPortraitFrameTexture
function p:GetTexture() return self.file end
function p:GetTextureFileID() return self.id end
function p:GetTextureFilePath() return self.path end
function r:GetTextureFilePath() return self.path end
function p:GetVertexOffset() return 0,0 end
p.bbfPixelRounded=true
local function check(key,id)
    local driver=A.profileRenderer
    local actual=driver:boundLayout(key)
    assert(actual==id,key.." expected "..tostring(id)..", got "..tostring(actual))
    if id then assert(driver:visibleRegionCount(key)>0) end
end
local function change()
    C.event("PLAYER_TARGET_CHANGED")
    C.run(.5,60)
end
local target="BetterBlizzFrames-Target-PlayerPortrait"
local player="BetterBlizzFrames-Player-"
C.command("test night snow heavy")
C.run(1,60)
local native=A.profileRenderer:boundLayout("target")
assert(native)
for _,mode in ipairs({"stock","sheet"}) do
    layout(mode)
    for _,case in ipairs({{"Rare-Silver",0,1},{"Gold",0,1},{"Gold-Winged",11,-4}}) do
        boss.bbfSelfElite=true
        local wing=case[1]=="Gold-Winged"
        boss.x,boss.w,boss.h=t.x+(wing and 72 or 66),wing and 110 or 100,wing and 90 or 100
        boss:SetAtlas("UI-HUD-UnitFrame-Target-PortraitOn-Boss-"..case[1])
        boss:SetPoint("TOPRIGHT",t,"TOPRIGHT",case[2],case[3])
        boss:SetShown(true)
        change()
        check("target",mode=="stock" and native or target)
    end
end
local reads=stats.reads
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.command("bbf")
assert(C.messages[#C.messages]:find("after combat"))
change()
check("target",target)
boss.bbfSelfElite=nil
change()
check("target",target) -- The winged gold atlas also occurs on NPC bosses.
boss.rotation=.25
change()
check("target",nil)
boss.rotation=nil
change()
check("target",target)
assert(stats.reads==reads,"elite check read protected geometry in combat")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
boss.bbfSelfElite=true
boss:SetPoint("TOPRIGHT",t,"TOPRIGHT",17,0)
change()
check("target",nil)
boss.bbfSelfElite=nil
boss:SetShown(false)

layout("-BigHealthbar-Reduced")
p.atlas,p.file,p.id=nil,420001,420001
r.file=420002
p.path,r.path=root.."-BigHealthbar-Reduced",root:upper().."-BIGHEALTHBAR-REDUCED.PNG"
playerSuffix=""
C.event("UI_SCALE_CHANGED")
change()
check("player",player.."big")
check("target",target.."-big")
C.command("bbf")
assert(C.messages[#C.messages-1]:find("BBF player") and C.messages[#C.messages-1]:find("198.00x71.00",1,true))
assert(C.messages[#C.messages]:find("BBF target") and C.messages[#C.messages]:find("bighealthbar-reduced.png",1,true))
p.path,r.path=nil,nil
local reduced={big=true,keepArt=false,reduced=true}
local xl={big=true,keepArt=false}
local hidden={noMana=true}
for _,case in ipairs({
    {"-BigHealthbar-Reduced",reduced,"big","-big"},
    {"-BigHealthbar",xl,"xl","-xl"},
    {"-NoMana",hidden,"noMana",""},
    {"-NoMana",reduced,"noMana","-big"},
    {"-BigHealthbar-Reduced-NoMana",hidden,"big",""},
}) do
    BBF.UpdateBigHealthbars(case[1],case[2])
    C.run(.5,60)
    check("player",player..case[3])
    check("target",target..case[4])
end
p.id,p.file,r.file=0,nil,nil
BBF.UpdateBigHealthbars("-BigHealthbar",reduced)
C.run(.5,60)
check("player",player.."xl")
check("target",target.."-big")
p.path,r.path="Interface/AddOns/Other/foo.png","Interface/AddOns/Other/foo.png"
p.id,r.file=420001,420002
BBF.UpdateBigHealthbars("-BigHealthbar",xl)
C.run(.5,60)
check("player",nil)
check("target",nil)
p.path,r.path=nil,nil
r:SetTexCoord(0,1,0,1)
BBF.UpdateBigHealthbars("",xl)
C.run(.5,60)
check("player",nil)
check("target",nil)
print("BBF live player/target layouts, opaque handles and self-elite artwork passed.")
