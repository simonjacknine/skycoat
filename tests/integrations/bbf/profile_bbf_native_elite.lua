-- BBF can leave the stock C60 rim intact. NPC dragons have no bbfSelfElite marker.
local C,A,host,_,stats=dofile("tests/fixtures/bbf_fixture.lua")(true)
local driver,dragon=A.profileRenderer,host.BossPortraitFrameTexture
local atlas="UI-HUD-UnitFrame-Target-PortraitOn"
local rare="UI-HUD-UnitFrame-Target-Rare-PortraitOn"
local function base(isRare)
    local rim=host.FrameTexture
    rim.w,rim.h=isRare and 192 or 194,isRare and 67 or 68
    rim:SetAtlas(isRare and rare or atlas)
end
local function check(suffix,shape,isRare)
    local panels,films,arc=0,0,false
    for _,panel in ipairs(C.frames) do
        if panel.parent==host then
            local painted=false
            for _,texture in ipairs(panel.textures) do
                local path=texture.shown and texture.path
                if path then
                    painted=true
                    assert(not path:find("BBFElite/",1,true),"NPC used BBF self-target art")
                    if path:find("Elite/",1,true) then
                        assert(shape and path:find("Elite/"..shape,1,true),"stale ornament "..path)
                        if path:find("R03",1,true) then films=films+1 end
                    elseif path:find("TargetArcR03",1,true) then arc=true end
                end
            end
            if painted then panels=panels+1 end
        end
    end
    if not suffix then
        assert(not driver:isBound("target") and panels==0 and driver:visibleRegionCount("target")==0)
        return
    end
    local layout=(isRare and rare or atlas.."-C60")..suffix
    assert(driver:matchesAnchor("target",layout,host,host.FrameTexture),"lost native layout "..layout)
    assert(driver:boundIntegration("target")=="BetterBlizzFrames","lost BBF target ownership")
    assert(panels==1 and driver:visibleRegionCount("target")>0,"missing or duplicate target panel")
    assert(films==(shape and 1 or 0) and arc==(not shape),"wrong portrait rain on "..layout)
end

local function change(suffix,shape,w,h,x,y,isRare)
    if suffix then base(isRare) end
    if shape then
        dragon.w,dragon.h=w,h
        dragon.x,dragon.y=host.x+116+x-w/2,host.y+50+y-h/2
        dragon:SetPoint("TOPRIGHT",host,"TOPRIGHT",x,y)
        dragon:SetAtlas(atlas..suffix)
    end
    dragon:SetShown(shape~=nil)
    C.event("PLAYER_TARGET_CHANGED")
    C.event("UNIT_CLASSIFICATION_CHANGED","target")
    C.run(.5,60)
    check(suffix,shape,isRare)
end

local function rareSilver()
    change("-Boss-Rare-Silver-Winged","silver",110,89,8,-7,true)
end

local function rareBoss()
    -- UnitIsBossMob overrides the ornament while the rare base stays in place.
    change("-Boss-Gold-Winged","rareWinged",110,90,11,-4,true)
end

C.command("test night rain heavy")
C.run(10,30)
check("")
for _,combat in ipairs({false,true}) do
    local reads=stats.reads
    if combat then
        C.combat=true
        C.event("PLAYER_REGEN_DISABLED")
    end
    change("-Boss-Gold","gold",100,100,0,1)
    -- BBF's hideRareDragonTexture sets the alpha of the ornament alone.
    -- A verified stock rim keeps its plain weather and regains its own
    -- contacts when the dragon becomes opaque again.
    dragon:SetAlpha(0)
    C.run(.5,30)
    check("")
    dragon:SetAlpha(1)
    C.run(.5,30)
    check("-Boss-Gold","gold")
    rareSilver()
    dragon:SetAlpha(0)
    C.run(.5,30)
    check("")
    dragon:SetAlpha(1)
    C.run(.5,30)
    check("-Boss-Rare-Silver-Winged","silver",true)
    rareBoss()
    change("-Boss-Gold-Winged","winged",110,90,11,-4)
    rareSilver()
    change("")
    if combat then assert(stats.reads==reads,"remeasured native target during lockdown") end
end
rareSilver()
C.unitTargetExists=false
TargetFrame:SetShown(false)
change()
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.5,60)
check()
-- The cleared target still has its rare base and a hidden dragon.
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.unitTargetExists=true
TargetFrame:SetShown(true)
change("")
rareSilver()
C.combat=false
C.event("PLAYER_REGEN_ENABLED")

-- BBF's optional player dragon and the NPC bank must share the prepared
-- ornament panel. Either one can already be visible when lockdown begins.
BBF={PlayerElite=function() end}
C,A,host,_,stats=dofile("tests/fixtures/bbf_fixture.lua")(true)
driver,dragon=A.profileRenderer,host.BossPortraitFrameTexture
local setOrnament=dofile("tests/fixtures/bbf_elite_fixture.lua")(C)
C.command("test night rain heavy")
setOrnament("Rare-Silver")
C.run(5,30)
local function self()
    base(false)
    dragon.w,dragon.h=100,100
    dragon.x,dragon.y=host.x+66,host.y+1
    dragon:SetPoint("TOPRIGHT",host,"TOPRIGHT",0,1)
    dragon.bbfSelfElite=true
    dragon:SetAtlas(atlas.."-Boss-Rare-Silver")
    dragon:SetShown(true)
    C.event("PLAYER_TARGET_CHANGED")
    C.run(.5,30)
    local view=assert(driver:boundPlayback("target"))
    assert(driver:boundLayout("target")==atlas.."-C60")
    assert(view.frame.point=="CENTER" and view.frame.w==194 and view.frame.h==68)
    local found=false
    for _,row in ipairs(view.classes.rainfilm) do
        if row.shown then
            assert(not row.texture.path:find("/Elite/",1,true))
            if row.texture.path:find("BBFElite/silver",1,true) then
                -- Native rim at (19,16), self ornament at (132,-1), padding (8,12).
                local tex=row.texture
                assert(tex.point=="TOPLEFT" and math.abs(tex.x-105)<.01 and math.abs(tex.y-29)<.01
                    and math.abs(tex.w-128)<.01 and math.abs(tex.h-128)<.01,
                    "rare base shifted the prepared BBF self contacts")
                found=true
            end
        end
    end
    assert(found,"missing self decoration")
end
base(true)
assert(not A.resolveWeatherProfile("target"),"prepared a marked self dragon on the rare base")
for _,start in ipairs({"normal","self","npc","rare"}) do
    dragon.bbfSelfElite=nil
    if start=="npc" then change("-Boss-Gold","gold",100,100,0,1)
    elseif start=="self" then self()
    elseif start=="rare" then rareSilver()
    else change("") end
    local reads=stats.reads
    C.combat=true
    C.event("PLAYER_REGEN_DISABLED")
    self()
    -- Blizzard can install the rare base before BBF clears the self marker.
    base(true)
    C.event("UNIT_CLASSIFICATION_CHANGED","target")
    C.run(.25,30)
    assert(not driver:isBound("target"),"self decoration leaked onto a rare NPC")
    dragon.bbfSelfElite=nil
    rareSilver()
    rareBoss()
    self()
    dragon.bbfSelfElite=nil
    change("-Boss-Gold","gold",100,100,0,1)
    change("-Boss-Gold-Winged","winged",110,90,11,-4)
    change("")
    assert(stats.reads==reads,"remeasured a self or NPC target during lockdown")
    C.combat=false
    C.event("PLAYER_REGEN_ENABLED")
    C.run(.5,30)
end
print("BBF keeps native rain across elite, rare, boss, self, normal and cleared targets.")
