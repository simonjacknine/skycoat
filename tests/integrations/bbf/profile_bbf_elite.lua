-- Separate Forever ornaments. Starter uses the Blizzard player atlas and
-- a reversed player crop on the target. Bodify uses the Reduced rims.
BBF={PlayerElite=function() end}
local C,A,t,layout,stats=dofile("tests/fixtures/bbf_fixture.lua")(true)
local p=PlayerFrame.PlayerFrameContainer
local boss=t.BossPortraitFrameTexture
local root="UI-HUD-UnitFrame-Target-PortraitOn-Boss-"
local function resolve(key)
    local parent,anchor,profile,w,h=A.resolveWeatherProfile(key)
    assert(parent and anchor and profile,"missing "..key)
    return profile,w,h,parent,anchor
end
local function check(key,shape)
    local profile,w,h,parent,anchor=resolve(key)
    assert(profile.dragon==shape,key.." expected "..tostring(shape)..", got "..tostring(profile.dragon))
    if not shape then return end
    assert(profile.unitFace and not profile.atContainerLevel)
    local player=key=="player"
    local wing=shape=="winged"
    local dx=player and 17 or w==194 and 19 or 18
    local dy=player and 14.5 or w==194 and 16 or 12.5
    local count=0
    for _,row in ipairs(profile.layers) do
        local path=row.phases and row.phases[1]
        if path then
            assert(not path:find("BBFPortrait",1,true) and not path:find("PortraitArc",1,true),
                "ordinary rim under the dragon")
            if path:find("BBFElite",1,true) then
                count=count+1
                assert(path:find(shape,1,true) and row.mirrorX==player)
                local left=player and (wing and -13 or 0) or (wing and 133 or 132)
                local top=player and (wing and 5 or 0) or (wing and 4 or -1)
                local scale=player and wing and 91/90 or 1
                local x=player and left+(wing and 110 or 100)-120 or left-8
                assert(math.abs(row.x+dx-x)<.01 and math.abs(dy-row.y-top+12*scale)<.01)
                assert(math.abs(row.width-128)<.01 and math.abs(row.height-128*scale)<.01)
                if row.class=="sand" then assert(#row.thaw==#row.phases) end
            end
        end
    end
    assert(count==4 and profile.variants[1][1].glass)
    if not player then assert(profile.targetFoot) end
    local view=A.newProfilePlayback(key)
    assert(view:bind(parent,anchor,profile,w,h,nil,3,1))
    for _,class in ipairs({"rainfilm","snow","ice","sand"}) do
        local found=false
        for _,row in ipairs(view.classes[class]) do
            if row.phases[1]:find("BBFElite",1,true) then
                assert((row.texture.uv and row.texture.uv[1]==1 or false)==player)
                found=true
            end
        end
        assert(found,class.." missing on "..key)
    end
    for _,class in ipairs({"rain","snowfall","sandstorm","wind","fog"}) do assert(view.classes[class]) end
    if w==198 then
        local upper,lower=unpack(view.classes.rainfilm)
        local file=anchor.atlas==nil and anchor:GetTexture()
        local top=type(file)=="string" and file:find("Reduced") and 19.5 or 11.5
        assert(math.abs(-upper.texture.y+upper.texture.h/2-top)<.01)
        assert(math.abs(-lower.texture.y+lower.texture.h/2-60)<.01)
    end
    view:bind(nil)
end
C.command("test night snow heavy")
C.run(1,60)
check("player",nil)
local d=C.native(p,"Texture",p.x-66,p.y,100,100,root.."Rare-Silver")
p.PlayerElite=d
d.points={{"TOPLEFT",p,"TOPLEFT",0,0}}
for _,k in ipairs({"GetNumPoints","GetPoint","GetVertexOffset","GetNumMaskTextures",
    "GetTextureFileID","SetAtlas","SetPoint","SetAlpha","SetShown"}) do d[k]=boss[k] end
function d:GetTexCoord() return 1,0,1,1,0,0,0,1 end
boss.bbfSelfElite=true
local function mode(name)
    local wing=name=="Gold-Winged"
    d.w,d.h=wing and 110 or 100,wing and 91 or 100
    d.x,d.y=p.x+(wing and -74 or -66),p.y+(wing and -.5 or 0)
    d:SetPoint("TOPLEFT",p,"TOPLEFT",wing and -13 or 0,wing and -5 or 0)
    d:SetAtlas(root..name)
    boss.w,boss.h=d.w,wing and 90 or 100
    boss.x,boss.y=t.x+(wing and 72 or 66),t.y+1
    boss:SetPoint("TOPRIGHT",t,"TOPRIGHT",wing and 11 or 0,wing and -4 or 1)
    boss:SetAtlas(root..name)
    boss:SetShown(true)
    BBF.PlayerElite()
    C.run(.5,60)
end
mode("Rare-Silver")
check("player","silver")
check("target","silver")
-- Player-normal export, with pixel-snapped edges on the base only.
local base=p.FrameTexture
base.bbfPixelRounded=true
base.w,base.h=356/1.8,128/1.8
local rounded,w,h=resolve("player")
for _,row in ipairs(rounded.layers) do
    if row.phases and row.phases[1]:find("BBFElite",1,true) then
        assert(math.abs(row.width*w/rounded.width-128)<.01)
        assert(math.abs(row.height*h/rounded.height-128)<.01)
        assert(math.abs((232-w)/2+row.x*w/rounded.width+20)<.01)
    end
end
base.w,base.h=198,71
for _,suffix in ipairs({"sheet","-BigHealthbar-Reduced"}) do
    layout(suffix)
    if suffix~="sheet" then
        local rim=p.FrameTexture
        rim.atlas=nil
        function rim:GetTexture() return "Interface/AddOns/BetterBlizzFrames/media/foreverTextures/Player-PortraitOn"..suffix..".png" end
    end
    for _,case in ipairs({{"Rare-Silver","silver"},{"Gold-Winged","winged"},{"Gold","gold"}}) do
        mode(case[1])
        for _,unit in ipairs({"player","target"}) do
            check(unit,case[2])
            assert(A.profileRenderer:visibleRegionCount(unit)>0)
        end
    end
end
local reads=stats.reads
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.event("PLAYER_TARGET_CHANGED")
C.run(.5,60)
assert(A.profileRenderer:isBound("target") and stats.reads==reads)
local function combatTarget(self,noSnow)
    boss.bbfSelfElite=self or nil
    boss:SetShown(self)
    C.event("PLAYER_TARGET_CHANGED")
    C.run(.5,60)
    assert(A.profileRenderer:visibleRegionCount("target")>0,self and "lost self Elite" or "lost plain target")
    assert(stats.reads==reads,"remeasured a protected target")
    local dragon,panels=false,0
    for _,frame in ipairs(C.frames) do
        if frame.parent==t then
            local painted=false
            for _,tex in ipairs(frame.textures) do
                if tex.shown and tex.path then
                    painted=true
                    if tex.path:find("BBFElite/gold",1,true) then dragon=true end
                    if noSnow then assert(not tex.path:find("S02",1,true)) end
                end
            end
            if painted then panels=panels+1 end
        end
    end
    assert(panels==1 and dragon==self,"wrong or duplicate target overlay")
end
combatTarget(false)
TargetFrame.spellbar:SetShown(true)
combatTarget(true)
TargetFrame.spellbar:SetShown(false)
A.setProfileClassEnabled("snow",false)
combatTarget(false,true)
combatTarget(true,true)
combatTarget(false,true)
A.setProfileClassEnabled("snow",true)
boss:SetShown(true)
assert(not A.profileRenderer:isBound("target"),"unmarked ornament must not borrow the self fit")
combatTarget(true)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
-- A plain target may also be the only one available before lockdown.
-- A preview may share its seed with live weather but disagree on thaw.
-- Switch scenes while the ordinary target is the inactive panel.
local function sceneSwap()
    local driver=A.profileRenderer
    local grow,thaw=A.newWeatherState(6257),A.newWeatherState(6257)
    grow.snow,thaw.snow=.8,.8
    grow.coverSeed,thaw.coverSeed=1234,1234
    grow.cold,thaw.cold=1,0
    grow.melt,thaw.melt=0,.4
    local function draw(self,state,tick)
        boss.bbfSelfElite=self or nil
        boss:SetShown(self)
        driver:checkVisibility("target")
        driver:update(state,tick,1,true,0)
    end
    draw(false,grow,99)
    draw(true,thaw,100)
    draw(false,thaw,101)
    local painted=false
    for _,frame in ipairs(C.frames) do
        if frame.parent==t then
            for _,tex in ipairs(frame.textures) do
                if tex.shown and tex.path then
                    assert(not tex.path:find("Grow",1,true),"stale growth after switching scenes")
                    if tex.path:find("Target/PortraitOnC60/S03Thaw",1,true) then painted=true end
                end
            end
        end
    end
    assert(painted)
    draw(true,thaw,102)
end
for _,kind in ipairs({"stock","sheet","-BigHealthbar-Reduced"}) do
    layout(kind)
    boss.bbfSelfElite=nil
    boss:SetShown(false)
    C.event("PLAYER_TARGET_CHANGED")
    C.run(.5,60)
    reads=stats.reads
    C.combat=true
    C.event("PLAYER_REGEN_DISABLED")
    combatTarget(true)
    boss:SetAlpha(0)
    C.run(.5,60)
    assert(A.profileRenderer:isBound("target"),"transparent self ornament removed the ordinary "..kind.." rim")
    boss:SetAlpha(1)
    combatTarget(false)
    combatTarget(true)
    if kind=="stock" then sceneSwap() end
    t.Portrait:RemoveMaskTexture(t.PortraitMask)
    assert(not A.profileRenderer:isBound("target"),"missing mask retained "..kind.." weather")
    t.Portrait:AddMaskTexture(t.PortraitMask)
    assert(A.profileRenderer:isBound("target"))
    C.combat=false
    C.event("PLAYER_REGEN_ENABLED")
    C.run(.5,60)
    boss:SetAlpha(0)
    check("target",nil)
    boss:SetAlpha(1)
    check("target","gold")
end
d:SetAlpha(0)
boss:SetAlpha(0)
C.run(.5,60)
check("player",nil)
check("target",nil)
d:SetAlpha(1)
boss:SetAlpha(1)
C.run(.5,60)
check("player","gold")
check("target","gold")
C.command("bbf")
assert(C.messages[#C.messages-1]:find("BBF elite gold",1,true))
assert(C.messages[#C.messages]:find("BBF elite gold",1,true))
boss.rotation=.25
assert(not A.resolveWeatherProfile("target"),"rotated dragon")
boss.rotation=nil
boss.stretch=3
assert(not A.resolveWeatherProfile("target"),"warped dragon")
boss.stretch=nil
d:SetPoint("TOPLEFT",p,"TOPLEFT",12,0)
assert(not A.resolveWeatherProfile("player"))
boss.bbfSelfElite=nil
assert(not A.resolveWeatherProfile("target"))
print("BBF Starter and Bodify separate dragon overlays, mirror, switches and alpha passed.")
