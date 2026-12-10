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
        segment(96.25,-18,96.25,19,1,0,"side"),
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
        segment(-96.25,-18,-96.25,18,-1,0,"side"),
    }
end

local function close(a,b,tolerance)
    return A.finite(a) and A.finite(b) and abs(a-b)<=tolerance
end
local function matchesUV(left,right,top,bottom,w,h,x1,x2,y1,y2)
    local du,dv=abs(x2-x1)*.25/w,abs(y2-y1)*.25/h
    return abs(left-x1)<=du and abs(right-x2)<=du and abs(top-y1)<=dv and abs(bottom-y2)<=dv
end
local function originalUV(art,w,h)
    if art.GetRotation and not close(art:GetRotation(),0,.0001) then return false end
    if not art.GetTexCoord then return true end
    local left,top,l2,bottom,right,t2,r2,b2 = art:GetTexCoord()
    if not (close(left,l2,.00001) and close(top,t2,.00001)
        and close(right,r2,.00001) and close(bottom,b2,.00001)) then return false end
    if matchesUV(left,right,top,bottom,w,h,0,1,0,1) then return true end
    local info = C_Texture.GetAtlasInfo(art:GetAtlas())
    return info and A.finite(info.leftTexCoord) and A.finite(info.rightTexCoord)
        and A.finite(info.topTexCoord) and A.finite(info.bottomTexCoord)
        and matchesUV(left,right,top,bottom,w,h,info.leftTexCoord,info.rightTexCoord,info.topTexCoord,info.bottomTexCoord)
end
A.originalEdgeUV = originalUV
local function child(seen,obj,parent)
    if A.edgeVisible(obj) and obj:GetParent()==parent then
        seen.parents[obj],seen.visible[obj]=parent,true
        return true
    end
end
local layouts={player={tree={}},target={tree={}}}
local generation=0
function A.invalidateUnitLayout()
    generation=generation+1
end
local function ordinarySize(key,art,owner)
    local cache=layouts[key]
    -- The texture or any ancestor may change scale between layout events.
    -- Sample the effective transform once and share it with all local boxes.
    local ax,ay=art:GetCenter()
    local scale=art:GetEffectiveScale()
    if not (A.finite(ax) and A.finite(ay) and A.finite(scale) and scale>0) then return end
    local rw,rh
    if art.IsAnchoringSecret and art.GetRect then
        local secret=art:IsAnchoringSecret()
        if issecretvalue and issecretvalue(secret) or secret then return end
        local _,_,width,height=art:GetRect()
        if issecretvalue and (issecretvalue(width) or issecretvalue(height)) then return end
        if A.finite(width) and A.finite(height) then rw,rh=width,height end
    end
    local w,h=cache.width,cache.height
    if not rw or cache.generation~=generation or art~=cache.art or owner~=cache.owner
        or scale~=cache.scale or rw~=cache.rectWidth or rh~=cache.rectHeight then
        w,h=art:GetSize()
        if key=="player" then
            if not (close(w,198,1) and close(h,71,1)) then return end
        elseif not ((close(w,194,1) and close(h,68,1)) or (close(w,192,1) and close(h,67,1))) then return end
        cache.generation,cache.art,cache.owner,cache.scale=generation,art,owner,scale
        cache.width,cache.height,cache.rectWidth,cache.rectHeight=w,h,rw,rh
    end
    local box=A.edgeBox(owner,art,nil,ax,ay,scale,cache.ownerBox)
    cache.ownerBox=box
    if box and close(box.left,-116,1) and close(box.right,116,1)
        and close(box.top,50,1) and close(box.bottom,-50,1) and originalUV(art,w,h) then
        return w,h,ax,ay,scale
    end
end

-- An unreadable obstacle invalidates this unit for this refresh. A hidden
-- public object has no footprint. No frame, region, unit value or aura is
-- modified. Do not query secret aura buttons or their contents.
local function allowed(seen,obj)
    if seen.parents[obj] then return true end
    local forbidden=obj.IsForbidden and obj:IsForbidden()
    if issecretvalue and issecretvalue(forbidden) or forbidden then return false end
    seen.parents[obj]=true
    return true
end
local function visibility(seen,obj)
    assert(not issecretvalue or not issecretvalue(obj))
    if not obj then return false end
    local previous=seen.visible[obj]
    if previous~=nil then return previous end
    assert(allowed(seen,obj))
    local value=obj:IsVisible()
    if issecretvalue and issecretvalue(value) then return nil end
    value=value and true or false
    seen.visible[obj]=value
    return value
end
-- Structural art must identify a known layout. Optional obstacles can reserve
-- their public bounds even when the client withholds their visibility.
local function shown(seen,obj)
    local value=visibility(seen,obj)
    assert(value~=nil)
    return value
end
local function skip(seen,...)
    for i=1,select("#",...) do
        local obj = select(i,...)
        assert(not issecretvalue or not issecretvalue(obj))
        if obj then seen[obj]=true end
    end
end
local function unitBox(g,seen,obj)
    return A.edgeBox(obj,g.anchor,nil,seen.x,seen.y,seen.scale,seen.box)
end
local function addBlock(g,seen,left,bottom,right,top)
    local i=#g.blocks+1
    local pool=seen and seen.scratch and seen.scratch.boxes
    local b=pool and pool[i]
    if not b then
        b={}
        if pool then pool[i]=b end
    end
    b.left,b.bottom,b.right,b.top=left,bottom,right,top
    g.blocks[i]=b
end
local function obstacle(g,seen,obj,pad)
    assert(not issecretvalue or not issecretvalue(obj))
    if not obj or seen[obj] or A.ownedFrames[obj] then return end
    seen[obj]=true
    if visibility(seen,obj)==false then return end
    local b = unitBox(g,seen,obj)
    if not b and obj:GetObjectType()=="FontString" then
        local w,h=obj:GetSize()
        if A.finite(w) and A.finite(h) and (w==0 or h==0) then return end
    end
    assert(b)
    if b.right<=b.left or b.top<=b.bottom then return end
    -- Effects are confined to the unit edges, including their short drips.
    if b.right < -160 or b.left > 160 or b.top < -40-A.iceFallDepth-4 or b.bottom > 100 then return end
    pad=pad or 1
    addBlock(g,seen,b.left-pad,b.bottom-pad,b.right+pad,b.top+pad)
end
local function obstacles(g,seen,...)
    for i=1,select("#",...) do obstacle(g,seen,(select(i,...))) end
end
local function portraitRim(g,seen,portrait,mask)
    local b=unitBox(g,seen,portrait)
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
    local scratch=seen.scratch
    local disks=scratch and scratch.portraitDisks
    local arc=scratch and scratch.portraitArc
    if not arc then
        disks={{x=-62,y=1,r=30.5}}
        arc={cx=-62,cy=1,r=32,a=math.rad(46),b=math.rad(165),face="top"}
        if scratch then scratch.portraitDisks,scratch.portraitArc=disks,arc end
    end
    g.disks=disks
    g.segments[#g.segments+1]=arc
end
local function rememberMembers(list,...)
    local count=select("#",...)
    for i=1,count do
        local obj=select(i,...)
        assert(not issecretvalue or not issecretvalue(obj))
        list[i]=obj
    end
    for i=#list,count+1,-1 do list[i]=nil end
    list.count=count
end
local function stillAttached(seen,list,frame,count)
    -- A removal and addition between polls can cancel out in GetNumChildren.
    -- Never query a forbidden member's parent (notably the aura container).
    for i=1,count do
        local obj=list[i]
        if not obj or not allowed(seen,obj) then return false end
        if seen.parents[obj]~=frame then
            local parent=obj:GetParent()
            if issecretvalue and issecretvalue(parent) or parent~=frame then return false end
            seen.parents[obj]=frame
        end
    end
    return true
end
local function visitMembers(g,seen,frame,list,enumerate,getCount,changed)
    if not getCount then
        obstacles(g,seen,enumerate(frame))
        return
    end
    local count=getCount(frame)
    assert(A.finite(count) and count>=0)
    local matches=not changed and count==list.count
    if matches and count>0 then
        -- Some public obstacles expose their bounds but withhold GetParent.
        -- Direct enumeration still establishes membership in that case.
        local ok,attached=pcall(stillAttached,seen,list,frame,count)
        matches=ok and attached
    end
    if not matches then
        list.count=nil
        rememberMembers(list,enumerate(frame))
    end
    for i=1,list.count do obstacle(g,seen,list[i]) end
end
local function contents(g,seen,frame,slot,childrenOnly)
    local visible=visibility(seen,frame)
    local cache=seen.tree[slot]
    if visible==false then
        if cache then cache.visible=false end
        return
    end
    if not cache then
        cache={regions={},children={}}
        seen.tree[slot]=cache
    end
    local changed=not visible or not cache.visible or cache.frame~=frame or cache.generation~=generation
    if not childrenOnly then
        visitMembers(g,seen,frame,cache.regions,frame.GetRegions,frame.GetNumRegions,changed)
    end
    visitMembers(g,seen,frame,cache.children,frame.GetChildren,frame.GetNumChildren,changed)
    cache.visible,cache.frame,cache.generation=visible,frame,generation
end
local function castingBar(g,seen,bar)
    if visibility(seen,bar)==false then return end
    obstacle(g,seen,bar,2)
    -- Mainline/CastingBarFrame.xml (Blizzard_UIPanels_Game):403-451. The
    -- shield, spell icon and spell text can lie outside the status bar's rect.
    obstacles(g,seen,bar.Icon,bar.BorderShield,bar.Border,bar.TextBorder,bar.Text,bar.CastTimeText)
end

local function player(g,seen,container,main,ctx)
    local portrait,name = container.PlayerPortrait,PlayerName
    local health,manaArea = main.HealthBarsContainer,main.ManaBarArea
    if not (child(seen,portrait,container) and child(seen,name,main) and child(seen,health,main)
        and child(seen,health.HealthBar,health) and child(seen,manaArea,main) and child(seen,manaArea.ManaBar,manaArea)) then return end
    if shown(seen,container.VehicleFrameTexture) or shown(seen,container.AlternatePowerFrameTexture)
        or shown(seen,container.FrameFlash) or shown(seen,main.AlternatePowerBarArea) then return end
    if shown(seen,main.StatusTexture) then
        if not (shown(seen,ctx.PlayerRestLoop) and A.edgeAtlas(main.StatusTexture)==playerAtlas.."-status") then return end
        skip(seen,main.StatusTexture)
    end
    -- Camelot/PlayerFrame.lua:9-18,50-54,75-101 supplies the effective
    -- name, level, health and power geometry in this client.
    skip(seen,container.PlayerPortraitMask,main.HitIndicator,manaArea,ctx.PlayerRestLoop)
    portraitRim(g,seen,portrait,container.PlayerPortraitMask)
    obstacles(g,seen,name,health,health.HealthBar,manaArea.ManaBar,main.LevelBackgroundCircle,PlayerLevelText)
    contents(g,seen,manaArea,"mana")
    contents(g,seen,main.HitIndicator,"hit")
    contents(g,seen,ctx.PlayerRestLoop,"rest")
    local managed = PlayerBottomManagedFrameContainer
    if visibility(seen,managed)~=false then
        local row=managed.BottomManagedLayoutContainer
        skip(seen,managed,row)
        contents(g,seen,managed,"managed")
        contents(g,seen,row,"row")
    end
    castingBar(g,seen,PlayerCastingBarFrame)
    obstacle(g,seen,PetFrame,2)
    obstacles(g,seen,ctx.GroupIndicator,PlayerFrameGroupIndicatorText)
    return health,manaArea.ManaBar
end

local function targetAuras(g,seen,auras,ctx)
    if auras then skip(seen,auras) end
    -- Shared/TargetFrameAuraContainer.xml wraps the native container in
    -- useForbiddenObjectTable. Its identity, visibility and anchors need
    -- not be available to addons. Reserve the whole stock flow on its
    -- configured side, even if it currently has zero auras.
    if not auras or auras.IsForbidden and auras:IsForbidden() then
        local w,h=g.width,g.height
        local left=-w*.5+5
        local above=g.owner.buffsOnTop
        if issecretvalue and issecretvalue(above) then
            addBlock(g,seen,left-16,-2048,left+126,2048)
        elseif above then
            addBlock(g,seen,left-16,h*.5-10,left+126,2048)
        else
            addBlock(g,seen,left-16,-2048,left+126,-h*.5+13)
        end
        return true
    end
    local visible=shown(seen,auras)
    if auras:GetParent()~=ctx then return false end
    seen.parents[auras]=ctx
    if not visible then return true end
    -- Mainline/TargetFrame.lua:5-7,535-558 anchors the only two native
    -- flows to the art itself. A moved or inaccessible anchor is ambiguous.
    if auras:GetNumPoints()~=1 then return false end
    local point,relative,other,x,y=auras:GetPoint(1)
    if relative~=g.anchor or not close(x,5,.05) then return false end
    local aboveOffset=-6
    if shown(seen,ctx.NumericalThreat) then aboveOffset=aboveOffset+ctx.NumericalThreat:GetHeight() end
    local above=point=="BOTTOMLEFT" and other=="TOPLEFT" and close(y,aboveOffset,.05)
    local below=point=="TOPLEFT" and other=="BOTTOMLEFT" and close(y,9,.05)
    if not (above or below) then return false end
    local scale = auras:GetEffectiveScale()
    if not A.finite(scale) or not close(scale/seen.scale,1,.005) then return false end
    -- Shared/TargetFrameAuraContainer.lua:448-458 explicitly makes layout
    -- dimensions secret. When they are public use just the live rectangle.
    -- Otherwise protect the full native 122-unit flow and its outward side
    -- (Shared/TargetFrameAuraShared.lua:6-21), leaving the opposite edge
    -- and the portrait tip available. Never infer a count from a secret.
    local w,h=g.width,g.height
    local left=-w*.5+x
    local edge=(above and h*.5 or -h*.5)+y
    local ok,b=pcall(unitBox,g,seen,auras)
    if ok and b then
        if not (close(b.left,left,1) and close(above and b.bottom or b.top,edge,1)) then return false end
    else
        addBlock(g,seen,left-16,(above and edge or -2048)-4,left+126,(below and edge or 2048)+4)
        return true
    end
    -- The 24-unit stealable border overhangs a 17-unit aura. Stack text is
    -- right-aligned on the icon (Shared/TargetFrameAuraButton.xml:18-21,44-48).
    addBlock(g,seen,b.left-16,b.bottom-4,b.right+4,b.top+4)
    return true
end
local function target(g,seen,container,main,ctx)
    local portrait,health,mana=container.Portrait,main.HealthBarsContainer,main.ManaBar
    if not (child(seen,portrait,container) and child(seen,main.Name,main) and child(seen,health,main)
        and child(seen,health.HealthBar,health) and mana and mana:GetParent()==main) then return end
    if shown(seen,container.Flash) then return end
    obstacle(g,seen,ctx.NumericalThreat,2)
    local dragon=container.BossPortraitFrameTexture
    -- Camelot/TargetFrameUtils.lua:9-18 chooses these three ornaments.
    -- Guard the entire shown ornament, leaving the bar-side rim usable.
    if shown(seen,dragon) and not bossArt[A.edgeAtlas(dragon)] then return end
    if not targetAuras(g,seen,ctx.Auras,ctx) then return end
    skip(seen,container.PortraitMask)
    -- Camelot/TargetFrame.lua:13-43,71-85 supplies these bounds at runtime.
    obstacle(g,seen,main.ReputationColor,.75)
    obstacles(g,seen,portrait,main.Name,health,health.HealthBar,mana,dragon)
    local tot=g.owner.totFrame
    if visibility(seen,tot)~=false then
        obstacle(g,seen,tot,2)
        obstacles(g,seen,tot.FrameTexture,tot.Portrait,tot.Name,tot.HealthBar,tot.ManaBar)
        -- Mainline/TargetFrame.xml:505-524 places ToT debuffs past its right edge.
    end
    contents(g,seen,tot,"tot",true)
    castingBar(g,seen,g.owner.spellbar)
    -- Camelot/ComboFrame.lua:14-19,72-86: its 1x1 parent contains
    -- independently positioned combo points around the target portrait.
    contents(g,seen,ComboFrame,"combo",true)
    return health,mana
end

local function resolve(key,seen,scratch)
    if key~="player" and key~="target" then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local isPlayer=key=="player"
    local owner=isPlayer and PlayerFrame or TargetFrame
    if not (A.edgeVisible(owner) and owner.unit==key and owner:GetObjectType()=="Button") then return end
    seen.parents[owner],seen.visible[owner]=true,true
    if not isPlayer then
        local exists=UnitExists and UnitExists("target")
        if issecretvalue and issecretvalue(exists) or not exists then return end
    end
    local prefix=isPlayer and "PlayerFrame" or "TargetFrame"
    local container,content=owner[prefix.."Container"],owner[prefix.."Content"]
    if not (child(seen,container,owner) and child(seen,content,owner)) then return end
    local main,ctx=content[prefix.."ContentMain"],content[prefix.."ContentContextual"]
    local art=container.FrameTexture
    if not (child(seen,main,content) and child(seen,ctx,content) and child(seen,art,container)
        and art:GetObjectType()=="Texture") then return end
    local w,h,x,y,scale=ordinarySize(key,art,owner)
    if not w then return end
    local atlas=A.edgeAtlas(art)
    if isPlayer and atlas~=playerAtlas or not isPlayer and not nativeTargetAtlas[atlas] then return end
    local g
    if scratch then
        g=A.nativeEdgeGeometry(owner,art,scratch,x,y,scale,w,h)
        if not g then return end
        local field=isPlayer and "playerSegments" or "targetSegments"
        local segments=scratch[field]
        if not segments then
            segments=isPlayer and playerSegments() or targetSegments()
            scratch[field]=segments
        end
        for i=1,#segments do g.segments[i]=segments[i] end
    else
        g={owner=owner,anchor=art,width=w,height=h,blocks={},segments=isPlayer and playerSegments() or targetSegments()}
    end
    seen.x,seen.y,seen.scale,seen.tree,seen.scratch=x,y,scale,layouts[key].tree,scratch
    skip(seen,art,container,content,main,ctx)
    local collect=isPlayer and player or target
    local health,mana=collect(g,seen,container,main,ctx)
    if not health then return end
    obstacles(g,seen,health.HealthBarText,health.LeftText,health.RightText,health.DeadText,health.UnconsciousText)
    obstacles(g,seen,mana.ManaBarText,mana.LeftText,mana.RightText)
    -- Direct unknown children/regions on the recognized layout are potential
    -- obstacles too. Never traverse the secure aura subtree or our own frames.
    contents(g,seen,owner,"owner")
    contents(g,seen,container,"container")
    contents(g,seen,content,"content")
    contents(g,seen,main,"main")
    contents(g,seen,ctx,"contextual")
    return g
end

local clearTable=wipe or table.wipe or function(list)
    for k in pairs(list) do list[k]=nil end
end
local freeScan={seen={},parents={},visible={},box={}}
function A.unitEdges(key,scratch)
    local work=freeScan or {seen={},parents={},visible={},box={}}
    freeScan=work.next
    work.seen.parents,work.seen.visible,work.seen.box=work.parents,work.visible,work.box
    local ok,g=pcall(resolve,key,work.seen,scratch)
    clearTable(work.seen)
    clearTable(work.parents)
    clearTable(work.visible)
    work.next,freeScan=freeScan,work
    if ok then return g end
end

-- Bind a small outdoor weather ledge before lockdown, including when the
-- target button is hidden. Only public visibility/atlas changes are needed
-- when a different unit appears. The bars, numeric threat, dragon, portrait
-- badges and target-of-target stay outside this conservative footprint.
function A.targetStandbyEdges()
    if InCombatLockdown and InCombatLockdown() then return end
    local owner=TargetFrame
    local container=owner and owner.TargetFrameContainer
    local art=container and container.FrameTexture
    if not art or owner:IsForbidden() or art:IsForbidden() or owner.unit~="target"
        or container:GetParent()~=owner or art:GetParent()~=container then return end
    local atlas=A.edgeAtlas(art)
    if not nativeTargetAtlas[atlas] then return end
    local w,h=ordinarySize("target",art,owner)
    if not w then return end
    local g={owner=owner,anchor=art,width=w,height=h,standby=true,blocks={},segments={
        segment(-89,27,-61,27,0,1,"top"),
        segment(-88,-23,-62,-23,0,-1,"bottom"),
        segment(-101,-15,-101,5,-1,0,"side"),
    }}
    targetAuras(g,nil,nil)
    return g
end

function A.targetStandbyVisible()
    if not A.edgeVisible(TargetFrame) then return false end
    local exists=UnitExists("target")
    -- The native button itself follows unit visibility. A private return
    -- value is never compared or used to select a different footprint.
    return issecretvalue and issecretvalue(exists) or exists
end
