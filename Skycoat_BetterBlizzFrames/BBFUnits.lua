local _,A=...
local bbf,readable=A.bbf,A.readableProfileValue
local player,target=A.playerFrame,A.targetFrame
local playerPrefix="BetterBlizzFrames-Player-"
local targetPrefix="BetterBlizzFrames-Target-"
local skin=bbf.targetSkin

-- A replacement sibling owns its surface even if its art is unsafe.
-- Only an unclaimed surface may fall through to the stock resolver.
local function resolvePlayer(key,lookup)
    local source=lookup(player.layout)
    if not source then return end
    local owner,container=player.begin()
    if not owner or not readable(owner.unit) or owner.unit~=key or not A.availableWeatherRegion(container) then return false end
    local spec,profile=bbf.resolve(key,owner,container,source)
    if spec==false then return false end
    if spec then return playerPrefix..spec.style,spec.parent,spec.anchor,spec.width,spec.height,nil,profile end

    -- Rounding, portrait reparenting and a separate ornament can all apply
    -- to an otherwise stock rim. Preserve its layout ID and palette family.
    local rim,w,h,style=player.rim(owner,container,bbf.playerSkin)
    if not rim then return false end
    local dragon=bbf.playerDragon(container,true)
    if dragon==false then return false end
    if style or dragon then
        local fit={style=style or "forever",width=198,height=71}
        if dragon then bbf.addDragon(fit,container,key,dragon) end
        profile=bbf.fit(key,source,fit)
        if not profile then return false end
    end
    return style and playerPrefix..style or player.layout,container,rim,w,h,nil,profile
end

local function playerVisible(parent,anchor,id,profile)
    if profile.bbfSpec then
        return bbf.visible("player",PlayerFrame,PlayerFrame.PlayerFrameContainer,parent,anchor,profile.bbfSpec)
    end
    local custom=id:sub(1,#playerPrefix)==playerPrefix
    return (custom or id==player.layout) and player.visible(parent,anchor)
        and (not custom or bbf.playerStyle(anchor)==id:sub(#playerPrefix+1))
        and bbf.playerDragon(parent)==profile.dragon
        and bbf.playerSkin.portrait(parent,anchor,custom)
end

local function stockSelf(source,container)
    -- Unreadable player art must never invalidate a verified target.
    local ok,other=pcall(skin.alternate,source,container)
    if ok then return other end
end

local function resolveTarget(key,lookup,prepare)
    local source=lookup(target.layout)
    if not source then return end
    local owner,container,dormant=target.begin(prepare)
    if not owner or not A.availableWeatherRegion(container) then return false end
    local spec,profile,other=bbf.resolve(key,owner,container,source,target.watch,dormant,prepare)
    if spec==false then return false end
    if spec then
        return target.binding(owner,targetPrefix..spec.style,spec.parent,spec.anchor,
            spec.width,spec.height,profile,dormant,profile,other)
    end

    local id,rim,dragon,w,h,x,y,scale,skinID=target.rim(owner,container,dormant,skin)
    if not id then return false end
    if skinID then
        local shape=skin.customDragon(dragon,container,true)
        if shape==false then return false end
        profile,other=skin.fit(source,skinID,shape,container,prepare)
        if not profile then return false end
        return target.binding(owner,id,container,rim,w,h,profile,dormant,profile,other)
    end
    local prepareStock=dormant and id==target.layout
    local selfElite
    if not prepareStock then selfElite=skin.selfElite(dragon,container,true) end
    if selfElite and id~=target.layout then return false end
    local fitted
    if selfElite then
        fitted=skin.fit(source,nil,selfElite,container)
        if not fitted then return false end
    elseif not prepareStock then
        if selfElite==nil and dragon:IsShown() and skin.hiddenElite(dragon,container,id,true) then
            id=target.layout
        else
            id=target.ornamentLayout(dragon,container,id,x,y,scale)
        end
    end
    profile=fitted or lookup(id)
    if not readable(profile) or not profile then return false end
    if prepare and source.alternateLayout and (id==target.layout or profile.contourLayouts) then
        local selfFit=fitted or stockSelf(source,container)
        if id==target.layout and not fitted then
            local npc=lookup(source.alternateLayout)
            other=bbf.stockOrnaments(npc,selfFit,false) or selfFit
        else
            local npc=fitted and lookup(source.alternateLayout) or profile
            fitted=bbf.stockOrnaments(npc,selfFit,fitted~=nil) or fitted
            profile,other=fitted or profile,source
        end
    elseif prepare and id==target.layout then
        other=fitted and source or stockSelf(source,container)
    end
    return target.binding(owner,id,container,rim,w,h,profile,dormant,fitted,other)
end

local function targetVisible(parent,anchor,id,profile)
    local exists=UnitExists("target")
    if not readable(exists) or not exists then return false end
    if profile.bbfSpec then
        return bbf.visible("target",TargetFrame,TargetFrame.TargetFrameContainer,parent,anchor,profile.bbfSpec)
    end
    if not target.visible(parent,anchor) then return false end
    local portrait,mask=parent.Portrait,parent.PortraitMask
    local host=bbf.portraitParent(TargetFrame,parent,portrait)
    if not host or not A.edgeVisible(host) or not A.profileArtwork.unmasked(anchor)
        or not A.edgeVisible(portrait) or not A.weatherRegionPainted(portrait)
        or not A.edgeVisible(mask) or not A.weatherRegionPainted(mask)
        or not target.maskedPortrait(portrait,mask) then return false end
    local dragon=parent.BossPortraitFrameTexture
    local shown=dragon:IsShown()
    if not readable(shown) then return false end
    -- Mirrored player art has no atlas. Validate the file and UVs before
    -- choosing a pre-positioned contour, including a rare NPC's silver wing.
    if id:sub(1,#skin.id)==skin.id then
        if skin.matches(anchor)~=id then return false end
        local shape=skin.customDragon(dragon,parent)
        if profile.preparedContours then return not not shape,shape end
        return shape==profile.dragon
    end
    local shape=skin.selfElite(dragon,parent)
    if profile.npc then
        if shape then return shape==profile.dragon and target.stockBase(anchor)==target.layout,"self" end
        if shape~=false or not shown then return false end
        return target.visibleOrnament(dragon,id,shown,profile,anchor)
    end
    if (shape or profile.dragon) and shape~=profile.dragon then return false end
    if shown and shape==nil and id==target.layout and not profile.contourLayouts
        and skin.hiddenElite(dragon,parent,target.stockBase(anchor),false) then return true end
    if shape then shown=false end
    return target.visibleOrnament(dragon,id,shown,profile,anchor)
end

bbf.playerSurface={id="player",resolve=resolvePlayer,visible=playerVisible}
bbf.targetSurface={id="target",resolve=resolveTarget,visible=targetVisible}
