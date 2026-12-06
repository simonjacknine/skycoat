local _, A = ...
local abs = math.abs
local playerAtlas = "ui-hud-unitframe-player-portraiton"
local targetAtlas = "ui-hud-unitframe-target-portraiton"
local rareAtlas = "ui-hud-unitframe-target-rare-portraiton"
local nativeTargetAtlas={[targetAtlas]=true,[targetAtlas.."-c60"]=true,[rareAtlas]=true}
A.nativeTargetAtlas=nativeTargetAtlas
local bossArt = {
    [targetAtlas.."-boss-gold"] = true,
    [targetAtlas.."-boss-gold-winged"] = true,
    [targetAtlas.."-boss-rare-silver-winged"] = true,
}

-- Forever 1.60.1.71139, Blizzard_UnitFrame.toc:28-34,46-57.
-- Mainline/PlayerFrame.xml:13-65 and Mainline/TargetFrame.xml:52-95 put the
-- actual portrait-on atlas at the center of the 232 x 100 secure button.
-- Insets follow the nameplate backing, lower power-bar bezel and portrait rim.
-- In HUD/UIUnitFrame.PNG the 1x player crop starts at (1,87) and measures
-- 198 x 71. The target starts at (1,229) and measures 192 x 67. The C60
-- target atlas is 194 x 68. See build-matched
-- Resources/AtlasInfo.lua:15492,15495,15556,15846,15856. All units below are
-- relative to the center of the native texture, with positive Y upwards.
local function segment(x1,y1,x2,y2,nx,ny,face)
    return {x1=x1,y1=y1,x2=x2,y2=y2,nx=nx,ny=ny,face=face}
end
local function playerSegments()
    return {
        segment(-39,24,88,24,0,1,"top"),
        segment(-24,-23,89,-23,0,-1,"bottom"),
        segment(-67,-31,-53,-31,0,-1,"bottom"),
        segment(95,-16,95,5,1,0,"side"),
    }
end
local function targetSegments()
    return {
        -- Leave a little more than one device pixel above the upper edge of
        -- the faction backing at common reduced UI scales.
        segment(-89,27,22,27,0,1,"top"),
        segment(-89,-22.5,23,-22.5,0,-1,"bottom"),
        segment(55,32.5,66,32.5,0,1,"top"),
        segment(54,-29.5,67,-29.5,0,-1,"bottom"),
        segment(-95,-15,-95,5,-1,0,"side"),
    }
end

local function close(a,b,tolerance)
    return A.finite(a) and A.finite(b) and abs(a-b)<=tolerance
end
local function originalUV(art)
    if art.GetRotation and not close(art:GetRotation(),0,.0001) then return false end
    if not art.GetTexCoord then return true end
    local left,top,l2,bottom,right,t2,r2,b2 = art:GetTexCoord()
    if not (close(left,l2,.00001) and close(top,t2,.00001)
        and close(right,r2,.00001) and close(bottom,b2,.00001)) then return false end
    if close(left,0,.00001) and close(top,0,.00001) and close(right,1,.00001) and close(bottom,1,.00001) then return true end
    local info = C_Texture.GetAtlasInfo(art:GetAtlas())
    return info and close(left,info.leftTexCoord,.00001) and close(right,info.rightTexCoord,.00001)
        and close(top,info.topTexCoord,.00001) and close(bottom,info.bottomTexCoord,.00001)
end
local function child(obj,parent)
    return A.edgeVisible(obj) and obj:GetParent()==parent
end
local function ordinarySize(key,art,owner)
    local w,h = art:GetSize()
    local dimensionsOK
    if key=="player" then dimensionsOK = close(w,198,.5) and close(h,71,.5)
    else dimensionsOK = (close(w,194,.5) and close(h,68,.5)) or (close(w,192,.5) and close(h,67,.5)) end
    local box = A.edgeBox(owner,art)
    return dimensionsOK and box and close(box.left,-116,1) and close(box.right,116,1)
        and close(box.top,50,1) and close(box.bottom,-50,1) and originalUV(art)
end

-- An unreadable obstacle invalidates this unit for this refresh. A hidden
-- public object has no footprint. No frame, region, unit value or aura is
-- modified. Do not query secret aura buttons or their contents.
local function shown(obj)
    if not obj then return false end
    assert(not obj.IsForbidden or not obj:IsForbidden())
    local value = obj:IsVisible()
    assert(not issecretvalue or not issecretvalue(value))
    return value
end
local function skip(seen,...)
    for i=1,select("#",...) do
        local obj = select(i,...)
        if obj then seen[obj]=true end
    end
end
local function obstacle(g,seen,obj,pad)
    if not obj or seen[obj] or A.ownedFrames[obj] then return end
    seen[obj]=true
    if not shown(obj) then return end
    local b = A.edgeBox(obj,g.anchor)
    if not b and obj:GetObjectType()=="FontString" then
        local w,h=obj:GetSize()
        if A.finite(w) and A.finite(h) and (w==0 or h==0) then return end
    end
    assert(b)
    if b.right<=b.left or b.top<=b.bottom then return end
    -- Effects are confined to the unit edges, including their short drips.
    if b.right < -160 or b.left > 160 or b.top < -100 or b.bottom > 100 then return end
    pad=pad or 1
    b.left,b.bottom,b.right,b.top=b.left-pad,b.bottom-pad,b.right+pad,b.top+pad
    g.blocks[#g.blocks+1]=b
end
local function obstacles(g,seen,...)
    for i=1,select("#",...) do obstacle(g,seen,(select(i,...))) end
end
local function portraitRim(g,seen,portrait,mask)
    local b=A.edgeBox(portrait,g.anchor)
    if not b or A.edgeAtlas(mask)~="ui-hud-unitframe-player-portrait-mask"
        or not (close(b.left,-92,1) and close(b.right,-32,1)
        and close(b.bottom,-29,1) and close(b.top,31,1)) then
        obstacle(g,seen,portrait,1)
        return
    end
    skip(seen,portrait)
    -- The 60-unit portrait is masked. Its transparent square corners
    -- leave the outside of the gilded circle free for sliding powder.
    g.portraitRim=true
    g.disks={{x=-62,y=1,r=30.5}}
    g.segments[#g.segments+1]={cx=-62,cy=1,r=32,a=math.rad(46),b=math.rad(165),face="top"}
end
local function contents(g,seen,frame)
    if not shown(frame) then return end
    obstacles(g,seen,frame:GetRegions())
    obstacles(g,seen,frame:GetChildren())
end
local function castingBar(g,seen,bar)
    if not shown(bar) then return end
    obstacle(g,seen,bar,2)
    -- Mainline/CastingBarFrame.xml (Blizzard_UIPanels_Game):403-451. The
    -- shield, spell icon and spell text can lie outside the status bar's rect.
    obstacles(g,seen,bar.Icon,bar.BorderShield,bar.Border,bar.TextBorder,bar.Text,bar.CastTimeText)
end

local function player(g,seen,container,main,ctx)
    local portrait,name = container.PlayerPortrait,PlayerName
    local health,manaArea = main.HealthBarsContainer,main.ManaBarArea
    if not (child(portrait,container) and child(name,main) and child(health,main)
        and child(health.HealthBar,health) and child(manaArea,main) and child(manaArea.ManaBar,manaArea)) then return end
    if shown(container.VehicleFrameTexture) or shown(container.AlternatePowerFrameTexture)
        or shown(container.FrameFlash) or shown(main.AlternatePowerBarArea) then return end
    if shown(main.StatusTexture) then
        if not (shown(ctx.PlayerRestLoop) and A.edgeAtlas(main.StatusTexture)==playerAtlas.."-status") then return end
        skip(seen,main.StatusTexture)
    end
    -- Camelot/PlayerFrame.lua:9-18,50-54,75-101 supplies the effective
    -- name, level, health and power geometry in this client.
    skip(seen,container.PlayerPortraitMask,main.HitIndicator,manaArea,ctx.PlayerRestLoop)
    portraitRim(g,seen,portrait,container.PlayerPortraitMask)
    obstacles(g,seen,name,health,health.HealthBar,manaArea.ManaBar,main.LevelBackgroundCircle,PlayerLevelText)
    contents(g,seen,manaArea)
    contents(g,seen,main.HitIndicator)
    contents(g,seen,ctx.PlayerRestLoop)
    local managed = PlayerBottomManagedFrameContainer
    if shown(managed) then
        local row=managed.BottomManagedLayoutContainer
        skip(seen,managed,row)
        contents(g,seen,managed)
        contents(g,seen,row)
    end
    castingBar(g,seen,PlayerCastingBarFrame)
    obstacle(g,seen,PetFrame,2)
    if shown(ctx.GroupIndicator) then obstacle(g,seen,PlayerFrameGroupIndicatorText) end
    return health,manaArea.ManaBar
end

local function targetAuras(g,seen,auras,ctx)
    skip(seen,auras)
    -- Shared/TargetFrameAuraContainer.xml wraps the native container in
    -- useForbiddenObjectTable. Its identity, visibility and anchors need
    -- not be available to addons. Reserve the whole stock flow on its
    -- configured side, even if it currently has zero auras.
    if not auras or auras.IsForbidden and auras:IsForbidden() then
        local w,h=g.anchor:GetSize()
        local left=-w*.5+5
        local above=g.owner.buffsOnTop
        if issecretvalue and issecretvalue(above) then
            g.blocks[#g.blocks+1]={left=left-16,right=left+126,bottom=-2048,top=2048}
        elseif above then
            g.blocks[#g.blocks+1]={left=left-16,right=left+126,bottom=h*.5-10,top=2048}
        else
            g.blocks[#g.blocks+1]={left=left-16,right=left+126,bottom=-2048,top=-h*.5+13}
        end
        return true
    end
    local visible=shown(auras)
    if auras:GetParent()~=ctx then return false end
    if not visible then return true end
    -- Mainline/TargetFrame.lua:5-7,535-558 anchors the only two native
    -- flows to the art itself. A moved or inaccessible anchor is ambiguous.
    if auras:GetNumPoints()~=1 then return false end
    local point,relative,other,x,y=auras:GetPoint(1)
    if relative~=g.anchor or not close(x,5,.05) then return false end
    local aboveOffset=-6
    if shown(ctx.NumericalThreat) then aboveOffset=aboveOffset+ctx.NumericalThreat:GetHeight() end
    local above=point=="BOTTOMLEFT" and other=="TOPLEFT" and close(y,aboveOffset,.05)
    local below=point=="TOPLEFT" and other=="BOTTOMLEFT" and close(y,9,.05)
    if not (above or below) then return false end
    local scale = auras:GetEffectiveScale()/g.anchor:GetEffectiveScale()
    if not close(scale,1,.005) then return false end
    -- Shared/TargetFrameAuraContainer.lua:448-458 explicitly makes layout
    -- dimensions secret. When they are public use just the live rectangle.
    -- Otherwise protect the full native 122-unit flow and its outward side
    -- (Shared/TargetFrameAuraShared.lua:6-21), leaving the opposite edge
    -- and the portrait tip available. Never infer a count from a secret.
    local w,h=g.anchor:GetSize()
    local left=-w*.5+x
    local edge=(above and h*.5 or -h*.5)+y
    local ok,b=pcall(A.edgeBox,auras,g.anchor)
    if ok and b then
        if not (close(b.left,left,1) and close(above and b.bottom or b.top,edge,1)) then return false end
    else
        b={left=left,right=left+122,bottom=above and edge or -2048,top=below and edge or 2048}
    end
    -- The 24-unit stealable border overhangs a 17-unit aura. Stack text is
    -- right-aligned on the icon (Shared/TargetFrameAuraButton.xml:18-21,44-48).
    b.left,b.right,b.bottom,b.top=b.left-16,b.right+4,b.bottom-4,b.top+4
    g.blocks[#g.blocks+1]=b
    return true
end
local function target(g,seen,container,main,ctx)
    local portrait,health,mana=container.Portrait,main.HealthBarsContainer,main.ManaBar
    if not (child(portrait,container) and child(main.Name,main) and child(health,main)
        and child(health.HealthBar,health) and mana and mana:GetParent()==main) then return end
    if shown(container.Flash) then return end
    obstacle(g,seen,ctx.NumericalThreat,2)
    local dragon=container.BossPortraitFrameTexture
    -- Camelot/TargetFrameUtils.lua:9-18 chooses these three ornaments.
    -- Guard the entire shown ornament, leaving the bar-side rim usable.
    if shown(dragon) and not bossArt[A.edgeAtlas(dragon)] then return end
    if not targetAuras(g,seen,ctx.Auras,ctx) then return end
    skip(seen,container.PortraitMask)
    -- Camelot/TargetFrame.lua:13-43,71-85 supplies these bounds at runtime.
    obstacle(g,seen,main.ReputationColor,.75)
    obstacles(g,seen,portrait,main.Name,health,health.HealthBar,mana,dragon)
    local tot=g.owner.totFrame
    if shown(tot) then
        obstacle(g,seen,tot,2)
        obstacles(g,seen,tot.FrameTexture,tot.Portrait,tot.Name,tot.HealthBar,tot.ManaBar)
        -- Mainline/TargetFrame.xml:505-524 places ToT debuffs past its right edge.
        obstacles(g,seen,tot:GetChildren())
    end
    castingBar(g,seen,g.owner.spellbar)
    if shown(ComboFrame) then
        -- Camelot/ComboFrame.lua:14-19,72-86: its 1x1 parent contains
        -- independently positioned combo points around the target portrait.
        obstacles(g,seen,ComboFrame:GetChildren())
    end
    return health,mana
end

local function resolve(key)
    if key~="player" and key~="target" then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local isPlayer=key=="player"
    local owner=isPlayer and PlayerFrame or TargetFrame
    if not (A.edgeVisible(owner) and owner.unit==key and owner:GetObjectType()=="Button") then return end
    if not isPlayer and (not UnitExists or not UnitExists("target")) then return end
    local prefix=isPlayer and "PlayerFrame" or "TargetFrame"
    local container,content=owner[prefix.."Container"],owner[prefix.."Content"]
    if not (child(container,owner) and child(content,owner)) then return end
    local main,ctx=content[prefix.."ContentMain"],content[prefix.."ContentContextual"]
    local art=container.FrameTexture
    if not (child(main,content) and child(ctx,content) and child(art,container)
        and art:GetObjectType()=="Texture" and ordinarySize(key,art,owner)) then return end
    local atlas=A.edgeAtlas(art)
    if isPlayer and atlas~=playerAtlas or not isPlayer and not nativeTargetAtlas[atlas] then return end
    local g={owner=owner,anchor=art,blocks={},segments=isPlayer and playerSegments() or targetSegments()}
    local seen={}
    skip(seen,art,container,content,main,ctx)
    local collect=isPlayer and player or target
    local health,mana=collect(g,seen,container,main,ctx)
    if not health then return end
    obstacles(g,seen,health.HealthBarText,health.LeftText,health.RightText,health.DeadText,health.UnconsciousText)
    obstacles(g,seen,mana.ManaBarText,mana.LeftText,mana.RightText)
    -- Direct unknown children/regions on the recognized layout are potential
    -- obstacles too. Never traverse the secure aura subtree or our own frames.
    contents(g,seen,owner)
    contents(g,seen,container)
    contents(g,seen,content)
    contents(g,seen,main)
    contents(g,seen,ctx)
    return g
end

function A.unitEdges(key)
    local ok,g=pcall(resolve,key)
    if ok then return g end
end

-- Bind a small outdoor weather ledge before lockdown, including when the
-- target button is hidden. Only public visibility/atlas changes are needed
-- when a different unit appears. The bars, numeric threat, dragon, portrait
-- badges and target-of-target stay outside this conservative footprint.
function A.targetStandbyEdges()
    local owner=TargetFrame
    local container=owner and owner.TargetFrameContainer
    local art=container and container.FrameTexture
    if not art or owner:IsForbidden() or art:IsForbidden() or owner.unit~="target"
        or container:GetParent()~=owner or art:GetParent()~=container then return end
    local atlas=A.edgeAtlas(art)
    if not nativeTargetAtlas[atlas] then return end
    if not ordinarySize("target",art,owner) then return end
    local g={owner=owner,anchor=art,standby=true,blocks={},segments={
        segment(-89,27,-61,27,0,1,"top"),
        segment(-88,-23,-62,-23,0,-1,"bottom"),
        segment(-101,-15,-101,5,-1,0,"side"),
    }}
    targetAuras(g,{},nil)
    return g
end

function A.targetStandbyVisible()
    if not A.edgeVisible(TargetFrame) then return false end
    local exists=UnitExists("target")
    -- The native button itself follows unit visibility. A private return
    -- value is never compared or used to select a different footprint.
    return issecretvalue and issecretvalue(exists) or exists
end
