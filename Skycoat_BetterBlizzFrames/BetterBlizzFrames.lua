local _, A = ...
local art, readable = A.profileArtwork, A.readableProfileValue
local bbf = {}
A.bbf = bbf

local function rimTolerance(region,scale)
    local rounded=region.bbfPixelRounded
    if not readable(rounded) or rounded~=true or not (PixelUtil and PixelUtil.GetPixelToUIUnitFactor) then return end
    local factor=PixelUtil.GetPixelToUIUnitFactor()
    if A.finite(factor) and factor>0 then return factor/scale+.01 end
end

-- Big Debuffs reparents the portrait, leaving its mask on the unit
-- container. The aura anchor is a sibling of the portrait. Only read
-- its parent, never watch or enumerate the individual aura buttons.
local function portraitParent(owner,container,portrait)
    if not A.availableWeatherRegion(portrait) then return end
    local layer=portrait:GetParent()
    if not A.availableWeatherRegion(layer) then return end
    if layer==container then return container end
    local anchor=owner.bbfBigDebuff
    if not A.availableWeatherRegion(anchor) or not anchor.GetParent or layer:GetObjectType()~="Frame" then return end
    local parent,host=layer:GetParent(),anchor:GetParent()
    if readable(parent) and parent==container and readable(host) and host==layer then return layer end
end

local layerChanges={"SetParent","SetScale","SetPoint","SetAllPoints","ClearAllPoints"}
local portraitChanges={"SetParent","SetScale","SetPoint","ClearAllPoints","AddMaskTexture","RemoveMaskTexture"}
local function playerSkin(container,rim,custom,watch,watchShape,x,y,scale)
    local rounded=rim.bbfPixelRounded
    if not readable(rounded) then return false end
    if rounded~=true and not custom then return true end
    local portrait,mask=container.PlayerPortrait,container.PlayerPortraitMask
    if watch then
        if not watch(portrait,true) or not watch(mask,true) then return false end
        -- Ignore the frequent portrait image updates. Only its shape matters.
        watchShape(portrait,portraitChanges)
        watchShape(mask,portraitChanges)
        watchShape(mask,art.textureChanges)
    end
    local parent=portraitParent(PlayerFrame,container,portrait)
    if not parent then return false end
    if parent~=container then
        if watch then
            if not watch(parent,true) then return false end
            watchShape(parent,layerChanges)
            if not art.rect(parent,x,y,232,100,scale) then return false end
        end
        if not A.edgeVisible(parent) then return false end
    end
    if not A.edgeVisible(portrait) or not A.edgeVisible(mask)
        or not A.weatherRegionPainted(portrait) or not A.weatherRegionPainted(mask)
        or mask:GetParent()~=container
        or A.edgeAtlas(mask)~="ui-hud-unitframe-player-portrait-mask" then return false end
    if portrait.GetNumMaskTextures then
        local count=portrait:GetNumMaskTextures()
        if not A.finite(count) or count~=1 then return false end
        local applied=portrait:GetMaskTexture(1)
        if not readable(applied) or applied~=mask then return false end
    end
    if not watch then return true end -- combat visibility check
    local px,py,w,h=portrait:GetRect()
    local mx,my,mw,mh=mask:GetRect()
    local near=art.near
    return near(portrait:GetEffectiveScale(),scale) and near(mask:GetEffectiveScale(),scale)
        and near(w,60) and near(h,60) and near(mw,60) and near(mh,60)
        and near(px,x+24) and near(py,y+21) and near(mx,x+24) and near(my,y+21)
end

-- Forever 2.2.5, healthbarLayouts.lua (SetTargetPlayerArt).
-- The original two-point CircleMask continues to follow the portrait.
local target={
    id="BetterBlizzFrames-Target-PlayerPortrait", width=198,height=71,x=1,y=2,
    portraitSize=60,portraitX=-24,portraitY=-16.5,
}
local playerAtlas="UI-HUD-UnitFrame-Player-PortraitOn"
local root="interface/addons/betterblizzframes/media/forevertextures/player-portraiton"
-- Reduced and NoNameBg keep the ring in place but move the upper rail.
local files={
    [root..".png"]="forever", [root.."-nomana.png"]="noMana",
    [root.."-bighealthbar.png"]="xl", [root.."-bighealthbar-nomana.png"]="xl",
    [root.."-bighealthbar-reduced.png"]="big", [root.."-bighealthbar-reduced-nomana.png"]="big",
    [root.."-nonamebg.png"]="noNameBg", [root.."-nonamebg-nomana.png"]="noNameBg",
}

local function path(value)
    if not readable(value) or type(value)~="string" or value=="" then return end
    local name=value:lower():gsub("[/\\]+","/"):gsub("^/","")
    if name:match("^interface/addons/betterblizzframes/media/") and not name:match("%.[^/]+$") then
        name=name..".png"
    end
    return name
end

-- A file ID identifies a Blizzard sheet, but isn't necessarily a usable
-- name for a local addon texture. Check both path getters before deciding.
-- The second return distinguishes restricted data from missing metadata.
local function texture(region)
    if not A.availableWeatherRegion(region) then return nil,true end
    local id=region.GetTextureFileID and region:GetTextureFileID()
    local raw=region.GetTexture and region:GetTexture()
    if not readable(id) or not readable(raw) then return nil,true end
    local name=path(raw)
    if name and name:match("^interface/addons/") then return name end
    local file=region.GetTextureFilePath and region:GetTextureFilePath()
    if not readable(file) then return nil,true end
    local resolved=path(file)
    if resolved and resolved:match("^interface/addons/") then return resolved end
    name=resolved or name
    local numeric=name and tonumber(name)
    if numeric then name=nil end
    if A.finite(id) and id>0 then return id,false,name end
    if A.finite(raw) and raw>0 then return raw,false,name end
    if name then return name end
    if A.finite(numeric) and numeric>0 then return numeric end
end
bbf.texture,bbf.path=texture,path

-- A local PNG may have only a numeric handle. Use the same live decisions
-- as bigPlayerHealthbar.lua, not GetPlayerFrameArtTexture alone (that
-- function returns NoMana even when no custom player art is active).
local function enabled(method)
    if type(method)~="function" then return false end
    local value=method()
    return readable(value) and value==true
end

local function playerFileStyle(region)
    local file,blocked,otherPath=texture(region)
    if blocked or otherPath then return end
    if type(file)=="string" then return files[file] end
    if not readable(BBF) or type(BBF)~="table" or type(BBF.GetPlayerFrameArtTexture)~="function"
        or not readable(region.bbfPixelRounded) or region.bbfPixelRounded~=true then return end
    if enabled(BBF.BigPlayerHealthbar) or enabled(BBF.PlayerManaHiddenArt) or enabled(BBF.PlayerNameBorderRemoved) then
        return files[path(BBF.GetPlayerFrameArtTexture())]
    end
end

function bbf.playerStyle(region)
    local atlas=region:GetAtlas()
    if not readable(atlas) or atlas and atlas~="" then return end
    local style=playerFileStyle(region)
    if not style or region.GetNumMaskTextures and not art.unmasked(region) then return end
    if region.GetVertexOffset then
        if art.original(region,198,71,0,1,0,1) then return style end
    elseif A.originalEdgeUV(region,198,71,0,1,0,1) then return style end
end

local function targetID(style)
    if style=="big" or style=="xl" or style=="noNameBg" then return target.id.."-"..style end
    return target.id
end

-- SetTargetPlayerArt uses the target's active health mirror. Its options
-- can differ from the player's and can change with the target.
local function targetFileStyle()
    if not readable(BBF) or type(BBF)~="table" or type(BBF.GetHealthbarMirror)~="function" then return end
    local mirror=BBF.GetHealthbarMirror(TargetFrame)
    if not readable(mirror) then return end
    local layout=mirror and mirror.layout
    if not readable(layout) then return end
    if layout and readable(layout.big) and layout.big==true then
        if readable(layout.keepArt) and layout.keepArt==false and readable(layout.reduced) then
            return layout.reduced and "big" or "xl"
        end
        return
    end
    if type(BBF.TargetNameBorderRemoved)=="function" then
        local removed=BBF.TargetNameBorderRemoved(TargetFrame)
        if not readable(removed) then return end
        if removed then return "noNameBg" end
    end
    if layout and readable(layout.noMana) and layout.noMana==true then return "noMana" end
end

function target.matches(region)
    local marked=region.bbfPlayerArt
    if not readable(marked) or marked~=true then return false end
    local atlas=region:GetAtlas()
    if not readable(atlas) or atlas and atlas~="" then return false end
    local file,blocked,otherPath=texture(region)
    if blocked then return false end
    if art.original(region,target.width,target.height,1,0,0,1) then
        local style=files[file]
        if not style and type(file)~="string" and not otherPath then style=targetFileStyle() end
        return style and targetID(style) or false
    end
    if not file then return false end
    -- SetTexture on the player atlas preserves only its file and UV crop.
    local info=C_Texture.GetAtlasInfo(playerAtlas)
    if not readable(info) or not info or not art.near(info.width,target.width) or not art.near(info.height,target.height)
        or not readable(info.file) or not readable(info.filename) then return false end
    local source=info.file or info.filename
    if file~=source and file~=path(source) then return false end
    local l,r,u,b=info.leftTexCoord,info.rightTexCoord,info.topTexCoord,info.bottomTexCoord
    return A.finite(l) and A.finite(r) and A.finite(u) and A.finite(b) and l<r and u<b
        and art.original(region,target.width,target.height,r,l,u,b) and target.id
end

-- PlayerElite is a mirrored overlay. UpdateSelfEliteBossTexture uses the
-- normal orientation and a different top right anchor on the self-target.
-- Modes 2 and 3 differ only by desaturation.
local dragons={
    ["ui-hud-unitframe-target-portraiton-boss-rare-silver"]="silver",
    ["ui-hud-unitframe-target-portraiton-boss-gold-winged"]="winged",
    ["ui-hud-unitframe-target-portraiton-boss-gold"]="gold",
}
function bbf.dragonAtlas(dragon)
    local shape=dragons[A.edgeAtlas(dragon)]
    if not shape then return false end
    local file=dragon.GetTextureFileID and dragon:GetTextureFileID()
    if not readable(file) or file and file~=0 and file~=8244541 and file~=8244544 then return false end
    if dragon.GetRotation and not art.near(dragon:GetRotation(),0) then return false end
    if dragon.GetVertexOffset then
        for i=1,4 do
            local x,y=dragon:GetVertexOffset(i)
            if not art.near(x,0) or not art.near(y,0) then return false end
        end
    end
    return shape
end

local function dragonBox(shape,player)
    local wing=shape=="winged"
    local dx=wing and (player and -13 or 11) or 0
    local dy=wing and (player and -5 or -4) or (player and 0 or 1)
    return dx,dy,wing and 110 or 100,wing and (player and 91 or 90) or 100
end

-- A marked self-target uses BBF's own atlas. On a replacement rim the
-- same texture can instead hold a Blizzard NPC dragon, including the
-- shorter winged silver atlas. Reserve "silver" for BBF's plain spine.
local function dragonShape(dragon,container,player,measure,allowNPC)
    if not readable(dragon) then return false end
    if not dragon then return end
    if not A.availableWeatherRegion(dragon) then return false end
    local shown=dragon:IsShown()
    if not readable(shown) then return false end
    if not shown or not A.weatherRegionPainted(dragon) then return end
    if not player then
        local marked=dragon.bbfSelfElite
        if not readable(marked) then return false end
        if marked~=true then
            if not allowNPC or marked then return false end
            local shape=A.targetFrame.npcOrnament(dragon,container,measure)
            return shape=="silver" and "silverWinged" or shape
        end
    end
    local shape=bbf.dragonAtlas(dragon)
    local parent=dragon:GetParent()
    if not shape or not readable(parent) or parent~=container or not art.unmasked(dragon) then return false end
    if measure then
        local point=player and "TOPLEFT" or "TOPRIGHT"
        local dx,dy,w,h=dragonBox(shape,player)
        local x,y=container:GetRect()
        if not art.anchored(dragon,point,container,point,dx,dy)
            or not art.rect(dragon,x+dx+(player and 0 or 232-w),y+100+dy-h,w,h,container:GetEffectiveScale()) then return false end
    end
    return shape
end

function bbf.playerDragon(container,measure)
    return dragonShape(container.PlayerElite,container,true,measure)
end

function target.selfElite(dragon,container,measure)
    return dragonShape(dragon,container,false,measure)
end

function target.customDragon(dragon,container,measure)
    return dragonShape(dragon,container,false,measure,true)
end

-- hideRareDragonTexture leaves a shown but transparent NPC dragon on
-- the stock rim. Require a real alpha reading and the complete atlas pair.
function target.hiddenElite(dragon,container,base,measure)
    local marked=dragon.bbfSelfElite
    if not base or not readable(marked) then return false end
    local alpha=dragon:GetAlpha()
    if not (A.finite(alpha) and alpha<=.002) then
        if not dragon.GetVertexColor then return false end
        local _,_,_,vertex=dragon:GetVertexColor()
        if not A.finite(vertex) or vertex>.002 then return false end
    end
    if marked then return marked==true and base==A.targetFrame.layout and bbf.dragonAtlas(dragon) end
    return A.targetFrame.npcOrnament(dragon,container,measure,base)
end

-- A rounded base can move by half a physical pixel while the ornament
-- remains at its logical TOPLEFT/TOPRIGHT. Map both rectangles just once.
local function placeDragon(spec,rim,shape,left,bottom,width,height)
    local x,y,w,h=rim:GetRect()
    -- A prepared self ornament belongs to the centered stock canvas,
    -- even when the currently selected NPC has the narrower rare rim.
    if spec.style=="c60" then
        x,y=x+(w-spec.width)/2,y+(h-spec.height)/2
        w,h=spec.width,spec.height
    end
    spec.dragon=shape
    spec.dragonX,spec.dragonY=(left-x)/w,(y+h-bottom-height)/h
    spec.dragonW,spec.dragonH=width/w,height/h
end

function bbf.addDragon(spec,container,key,shape,dragon,rim)
    dragon=dragon or container[key=="player" and "PlayerElite" or "BossPortraitFrameTexture"]
    placeDragon(spec,rim or container.FrameTexture,shape,dragon:GetRect())
end

local function targetSpec(id)
    local spec={style="c60",width=194,height=68}
    if id then
        spec.style=id==target.id and "forever" or id==targetID("big") and "big"
            or id==targetID("xl") and "xl" or "noNameBg"
        spec.width,spec.height=198,71
    end
    return spec
end

function target.fit(source,id,shape,container,prepare)
    if not source or source.width~=194 or source.height~=68 then return end
    if not id and not shape then return source end
    local spec=targetSpec(id)
    spec.parent,spec.anchor=container,container.FrameTexture
    if shape then bbf.addDragon(spec,container,"target",shape) end
    return bbf.fitTarget(source,spec,prepare)
end

-- Project the logical container anchor onto the actual (possibly rounded)
-- rim before lockdown. No visible player dragon is needed for NPCs.
function bbf.targetOrnamentSpec(spec,name)
    local fit={}
    for k,v in pairs(spec) do fit[k]=v end
    local dx,dy,w,h
    if name=="silver" then
        dx,dy,w,h=dragonBox(name,false)
    else
        dx,dy,w,h=A.targetFrame.ornamentBox(name=="silverWinged" and "silver" or name)
    end
    local x,y,cw,ch=spec.parent:GetRect()
    placeDragon(fit,spec.anchor,name,x+cw+dx-w,y+ch+dy-h,w,h)
    return fit
end

-- Stock C60 already has a native NPC bank. Only BBF's optional self
-- dragon needs fitting onto that canvas.
function target.alternate(source,container)
    local shape=bbf.playerDragon(PlayerFrame.PlayerFrameContainer,true)
    if not shape then return end
    local spec=targetSpec()
    spec.parent,spec.anchor=container,container.FrameTexture
    return bbf.fit("target",source,bbf.targetOrnamentSpec(spec,shape))
end

-- A BBF skin can replace the visible rim with a sibling of the stock
-- container. Resolve it before testing Blizzard's original texture/alpha.
-- nil delegates to the original resolver, false suppresses an unsafe fallback.
local playerBegin,playerWatch,_,clearPlayer=art.observer("player",{playerAtlas})
bbf.clearPlayer=clearPlayer
local function visible(region,dormant)
    if not dormant then return A.edgeVisible(region) and A.weatherRegionPainted(region) end
    local shown=region:IsShown()
    return readable(shown) and shown and A.weatherRegionPainted(region)
end
local function dormantVisible(region) return visible(region,true) end

function bbf.resolve(key,owner,container,source,watch,dormant,prepare)
    if not watch then
        if not playerBegin() then return false end
        watch=playerWatch
    end
    local test=dormant and dormantVisible or visible
    local spec=bbf.classic(key,owner,container,watch,test)
    local check=bbf.classicVisible
    if spec==nil then
        spec=bbf.compact(key,owner,container,watch,test)
        check=bbf.compactVisible
    end
    if spec==nil then
        spec=bbf.retail(key,owner,container,watch,test)
        check=bbf.retailVisible
    end
    if spec==nil and key=="player" then
        -- Even a disabled dragon can remain shown at zero alpha. Follow it
        -- independently of the portrait's own visibility and fade group.
        local dragon=container.PlayerElite
        if A.availableWeatherRegion(dragon) then watch(dragon,"Texture",nil,"local",art.textureChanges) end
    end
    if not spec then return spec end
    if key=="player" then
        local vehicle,alternate=container.VehicleFrameTexture,container.AlternatePowerFrameTexture
        if not watch(vehicle,"Texture",container,"local") or not watch(alternate,"Texture",container,"local")
            or test(vehicle) or test(alternate) then return false end
    end
    spec.check=check
    local profile,other
    if key=="target" then
        profile,other=bbf.fitTarget(source,spec,prepare)
    else
        profile=bbf.fit(key,source,spec)
        if profile then profile.bbfSpec=spec end
    end
    if not profile then return false end
    return spec,profile,other
end

function bbf.visible(key,owner,container,parent,anchor,spec)
    if not owner or not readable(owner.unit) or owner.unit~=key or not A.edgeVisible(owner)
        or parent~=spec.parent or anchor~=spec.anchor then return false end
    if key=="player" and (visible(container.VehicleFrameTexture) or visible(container.AlternatePowerFrameTexture)) then return false end
    return spec.check(key,owner,container,spec)
end

-- One-shot inspection only. Keep the two units independent, including when
-- one is missing or its texture data cannot be read.
local function inspect(key,owner)
    if not A.availableWeatherRegion(owner) or not A.edgeVisible(owner) then return "hidden" end
    local container=key=="player" and owner.PlayerFrameContainer or owner.TargetFrameContainer
    local host=owner.ClassicFrame or owner.noPortraitMode or container
    if not A.availableWeatherRegion(host) then return "no host" end
    local rim=host.Texture or host.FrameTexture
    if not A.availableWeatherRegion(rim) then return "no rim" end
    local kind=owner.ClassicFrame and "Classic" or owner.noPortraitMode and "No Portrait" or "Portrait"
    if owner.noPortraitMode and A.availableWeatherRegion(owner.bbfPixelHealthBox) and not visible(rim) then
        kind,rim="Pixel",owner.bbfPixelHealthBox
    end
    local x,y,w,h=rim:GetRect()
    local ox,oy,_,oh=owner:GetRect()
    local file,blocked,other=texture(rim)
    local name=A.edgeAtlas(rim) or other or file
    if type(name)=="string" then name=name:match("[^/]+$") end
    local details=blocked and "restricted" or tostring(name or "unnamed")
    if not blocked and host==container and not A.edgeAtlas(rim) then
        local style
        if key=="player" then style=playerFileStyle(rim)
        elseif readable(rim.bbfPlayerArt) and rim.bbfPlayerArt==true then
            style=files[file] or (not other and type(file)~="string" and targetFileStyle())
        end
        if style then kind=kind.." "..style end
    end
    if rim.GetTexCoord then
        local l,u,_,b,r=rim:GetTexCoord()
        if A.finite(l) and A.finite(r) and A.finite(u) and A.finite(b) then
            details=details..(" · UV %.3g/%.3g/%.3g/%.3g"):format(l,r,u,b)
        end
    end
    if A.finite(x) and A.finite(y) and A.finite(w) and A.finite(h) and A.finite(ox) and A.finite(oy) and A.finite(oh) then
        details=details..(" · %.2fx%.2f @ %+.2f,%+.2f"):format(w,h,x-ox,y+h-oy-oh)
    end
    if host==container then
        local shape=dragonShape(container[key=="player" and "PlayerElite" or "BossPortraitFrameTexture"],
            container,key=="player",true,true)
        if shape and key=="target" and not container.BossPortraitFrameTexture.bbfSelfElite then
            details=details.." · NPC "..shape
        elseif shape then details=details.." · BBF elite "..shape
        elseif shape==false then details=details.." · other ornament" end
    end
    return kind.." · "..details
end

function bbf.report(say)
    if InCombatLockdown and InCombatLockdown() then say("Run /skycoat bbf after combat.");return end
    for _,key in ipairs({"player","target"}) do
        local ok,details=pcall(inspect,key,key=="player" and PlayerFrame or TargetFrame)
        local layout=A.boundLayout(key) or "idle"
        say("BBF "..key.." · "..layout.." · "..(ok and details or "unavailable"))
    end
end

-- These policies belong to this adapter. Native validation takes them as
-- arguments only while resolving a surface owned by this integration.
bbf.rimChanges={"SetRoundLayoutToNearestPixel"}
for _,method in ipairs(art.textureChanges) do table.insert(bbf.rimChanges,method) end
bbf.rimTolerance=rimTolerance
bbf.portraitParent=portraitParent
bbf.playerSkin={identify=bbf.playerStyle,portrait=playerSkin,tolerance=rimTolerance,rimChanges=bbf.rimChanges}
target.rimChanges,target.tolerance,target.portraitParent=bbf.rimChanges,rimTolerance,portraitParent
bbf.targetSkin=target

function bbf.bindUnits(invalidate,watch)
    bbf.watchClassic=watch
    -- Recheck only after a layout change has finished. SetTexture can run
    -- before the replacement sibling or its metadata has been finalized.
    if not readable(BBF) or type(BBF)~="table" then return end
    watch(BBF,{"ClassicFrames","UpdateClassicHiddenMana","UpdateBigPlayerHealthbar",
        "UpdateBigHealthbars","ApplyRetailTextures","UpdateNoPortraitManaVisibility",
        "PlayerElite","RefreshSelfEliteTargets"},function()
        invalidate("player")
        invalidate("target")
    end)
    watch(BBF,{"UpdateClassicHDElite"},function(frame)
        if readable(frame) and frame==TargetFrame then invalidate("target") end
    end)
end
