-- BBF can leave the stock C60 rim intact. NPC dragons have no bbfSelfElite marker.
local C,A,host,_,stats=dofile("tests/fixtures/bbf_fixture.lua")(true)
local driver,dragon=A.profileRenderer,host.BossPortraitFrameTexture
local atlas="UI-HUD-UnitFrame-Target-PortraitOn"
local function check(suffix,shape)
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
    local layout=atlas.."-C60"..suffix
    assert(driver:matchesAnchor("target",layout,host,host.FrameTexture),"lost native layout "..layout)
    assert(driver:boundIntegration("target")=="BetterBlizzFrames","lost BBF target ownership")
    assert(panels==1 and driver:visibleRegionCount("target")>0,"missing or duplicate target panel")
    assert(films==(shape and 1 or 0) and arc==(not shape),"wrong portrait rain on "..layout)
end

local function change(suffix,shape,w,h,x,y)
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
    check(suffix,shape)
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
    change("-Boss-Gold-Winged","winged",110,90,11,-4)
    change("")
    if combat then assert(stats.reads==reads,"remeasured C60 during lockdown") end
end
C.unitTargetExists=false
TargetFrame:SetShown(false)
change()
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.5,60)
check()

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
    local found=false
    for _,row in ipairs(view.classes.rainfilm) do
        if row.shown then
            assert(not row.texture.path:find("/Elite/",1,true))
            if row.texture.path:find("BBFElite/silver",1,true) then found=true end
        end
    end
    assert(found,"missing self decoration")
end
for _,start in ipairs({"normal","self","npc"}) do
    dragon.bbfSelfElite=nil
    if start=="npc" then change("-Boss-Gold","gold",100,100,0,1)
    elseif start=="self" then self()
    else change("") end
    C.combat=true
    C.event("PLAYER_REGEN_DISABLED")
    self()
    dragon.bbfSelfElite=nil
    change("-Boss-Gold","gold",100,100,0,1)
    change("-Boss-Gold-Winged","winged",110,90,11,-4)
    change("")
    C.combat=false
    C.event("PLAYER_REGEN_ENABLED")
    C.run(.5,30)
end
print("BBF keeps native C60 rain across NPC elite, winged, self, normal and cleared targets.")
