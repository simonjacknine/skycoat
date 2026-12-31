-- BBF Forever replaces the rim but keeps Blizzard's NPC ornament on the
-- 232x100 container. No player dragon or bbfSelfElite marker is involved.
local matrix=dofile("tests/helpers/weather_visibility.lua")
local C,A,host,layout,stats=dofile("tests/fixtures/bbf_fixture.lua")(true)
local driver,rim,dragon=A.profileRenderer,host.FrameTexture,host.BossPortraitFrameTexture
local atlas="UI-HUD-UnitFrame-Target-PortraitOn-Boss-"
local gold={"Gold","gold",100,100,0,1}
local winged={"Gold-Winged","winged",110,90,11,-4}
local silver={"Rare-Silver-Winged","winged",110,89,8,-7}

local function retailArt(style,rare)
    -- BBF 2.2.6b retailTextures.lua, PREPATCH_BASE and SetRetailArt.
    -- The rare crop still comes from 4642466 with Prepatch enabled.
    local whole=style=="prepatch" and not rare or nil
    rim.w,rim.h,rim.bbfRetailUnit,rim.bbfRetailAlwaysSize=192,67,"target",true
    rim:SetTexture(whole and "Interface/AddOns/BetterBlizzFrames/media/prepatchTextures/Target-PortraitOn.png" or 4642466)
    rim.bbfRetailPrepatch,rim.bbfRetailWhole=whole,whole
    rim.bbfRetailArt=rare and "Target-Rare-PortraitOn" or "Target-PortraitOn"
    if whole then rim:SetTexCoord(0,1,0,1)
    else rim:SetTexCoord(.0004882812,.1879882812,rare and .5732421875 or .4404296875,
        rare and .7041015625 or .5712890625) end
end

local function check(style,npc,retail)
    local label=style.." "..(npc and npc[1] or "ordinary")
    assert(driver:boundIntegration("target")=="BetterBlizzFrames" and driver:visibleRegionCount("target")>0,
        "lost BBF target weather on "..label)
    local panels,films,rails=0,0,0
    for _,panel in ipairs(C.frames) do
        if panel.parent==host then
            assert(not panel.mouse and not panel.wheel,"target is no longer click-through")
            local painted=false
            for _,tex in ipairs(panel.textures) do
                local path=tex.shown and tex.path
                if path then
                    painted=true
                    assert(not path:find("^Elite/"),"native rails over BBF on "..label)
                    if path:find("BBFElite/",1,true) then
                        assert(npc and path:find("BBFElite/"..npc[2],1,true),"stale dragon on "..label)
                        if path:find("R03",1,true) then
                            films=films+1
                            local _,_,w,h,x,y=unpack(npc)
                            local left,top=retail and 20 or 18,retail and 16.5 or 12.5
                            local sy=h/(w==100 and 100 or 90)
                            assert(tex.point=="TOPLEFT" and tex.relative=="TOPLEFT"
                                and math.abs(tex.x-(232+x-w-left-8))<.01 and math.abs(tex.y-(top+y+12*sy))<.01
                                and math.abs(tex.w-128)<.01 and math.abs(tex.h-128*sy)<.01,
                                "misaligned dragon film on "..label)
                        end
                    elseif npc and path:find("LedgeR03",1,true) then
                        local upper=retail and 9 or style=="-NoNameBg" and 29.5
                            or style=="-BigHealthbar-Reduced" and 19.5 or 11.5
                        local contact=path:find("LowerLedge",1,true) and (retail and 56.5 or 60) or upper
                        assert(math.abs(-tex.y+tex.h/2-contact)<.01,"misaligned BBF rail on "..label)
                        rails=rails+1
                    elseif npc then
                        assert(not path:find("BBFPortrait/Arc",1,true) and not path:find("BBFPortrait/Flat",1,true),"ordinary arc under dragon on "..label)
                    end
                end
            end
            if painted then panels=panels+1 end
        end
    end
    assert(panels==1 and films==(npc and 1 or 0) and (not npc or rails==2),"wrong contacts on "..label)
end

C.command("test night rain heavy")
C.run(6,60)
for _,style in ipairs({"sheet","-NoMana","-BigHealthbar","-BigHealthbar-Reduced","-NoNameBg","retail","prepatch"}) do
    local retail=style=="retail" or style=="prepatch"
    layout(retail and "stock" or style)
    local function change(npc,rare)
        if retail then retailArt(style,rare) end
        if npc then
            local name,_,w,h,x,y=unpack(npc)
            dragon.w,dragon.h=w,h
            dragon.x,dragon.y=host.x+116+x-w/2,host.y+50+y-h/2
            dragon:SetPoint("TOPRIGHT",host,"TOPRIGHT",x,y)
            dragon:SetAtlas(atlas..name)
        end
        dragon:SetShown(npc~=nil)
        C.event("PLAYER_TARGET_CHANGED")
        C.event("UNIT_CLASSIFICATION_CHANGED","target")
        C.run(.5,60)
        check(style,npc,retail)
    end
    change()
    local points,watched=0,{}
    if style~="prepatch" then
        for _,frame in ipairs(C.frames) do
            if frame.parent==host then
                for _,texture in ipairs(frame.textures) do
                    local set=texture.SetPoint
                    watched[texture]=set
                    function texture:SetPoint(...) points=points+1; return set(self,...) end
                end
            end
        end
    end
    for _,combat in ipairs({false,true}) do
        local reads=stats.reads
        if combat then
            C.combat=true
            C.event("PLAYER_REGEN_DISABLED")
        end
        change(gold)
        -- hideFrames.lua can hide only the dragon while leaving it shown.
        dragon:SetAlpha(0)
        C.run(.5,60)
        check(style,nil,retail)
        dragon:SetAlpha(1)
        C.run(.5,60)
        check(style,gold,retail)
        change(silver,true)
        change(winged,true)
        change(winged)
        change()
        if combat then
            assert(stats.reads==reads,"remeasured "..style.." in combat")
            C.combat=false
            C.event("PLAYER_REGEN_ENABLED")
        end
    end
    for texture,set in pairs(watched) do texture.SetPoint=set end
    assert(points==0,"repositioned prepared contacts on a same-rim swap ("..style.."): "..points)
    for _,npc in ipairs({gold,silver,winged}) do
        change(npc,npc==silver)
        matrix.check(C,A,{target="full"})
        C.command("test night rain heavy")
        C.run(6,30)
    end
    if style=="sheet" then
        -- A prepared peer must inherit the target's local controls, even
        -- on a mid-combat switch from the plain rim to the first dragon.
        A.setSurfaceProfile("target",2)
        A.setSurfaceEffectEnabled("target","rain",false)
        change()
        C.combat=true
        C.event("PLAYER_REGEN_DISABLED")
        for _,npc in ipairs({gold,silver,winged}) do
            change(npc,npc==silver)
            assert(driver:boundPlayback("target").tier==2)
            assert(not matrix.visible(A,"target","rain") and matrix.visible(A,"player","rain"))
        end
        C.combat=false
        C.event("PLAYER_REGEN_ENABLED")
        A.resetSurfaceEffects("target")
        A.setSurfaceProfile("target",0)
        C.run(.6,30)
        assert(matrix.visible(A,"target","rain"))
    end
    change(gold)
    C.unitTargetExists=false
    TargetFrame:SetShown(false)
    C.event("PLAYER_TARGET_CHANGED")
    C.run(.5,30)
    assert(not driver:isBound("target") and driver:visibleRegionCount("target")==0,"weather after clearing "..style)
    C.unitTargetExists=true
    TargetFrame:SetShown(true)
    change(gold)
    local getFile=dragon.GetTextureFileID
    function dragon:GetTextureFileID() return 123456 end
    assert(not A.resolveWeatherProfile("target"),"wrong sheet behind valid atlas on "..style)
    dragon.GetTextureFileID=getFile
    dragon.rotation=.25
    assert(not A.resolveWeatherProfile("target"),"rotated NPC dragon on "..style)
    dragon.rotation=nil
    dragon:SetPoint("TOPRIGHT",host,"TOPRIGHT",5,0)
    assert(not A.resolveWeatherProfile("target"),"displaced NPC dragon on "..style)
    dragon:SetPoint("TOPRIGHT",host,"TOPRIGHT",0,1)
    dragon:SetAtlas("Foreign-Ornament")
    assert(not A.resolveWeatherProfile("target"),"foreign NPC dragon on "..style)
    dragon:SetShown(false)
end
assert(stats.scans==0)
print("BBF custom Forever, Retail and Prepatch NPC contacts passed.")
