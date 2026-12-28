local _, A = ...
local art = A.profileArtwork
local near, readable = art.near, A.readableProfileValue
local normal = "UI-HUD-UnitFrame-Target-PortraitOn"
local rare = "UI-HUD-UnitFrame-Target-Rare-PortraitOn"
local c60 = normal.."-C60"
local gold, winged, silver = "-Boss-Gold", "-Boss-Gold-Winged", "-Boss-Rare-Silver-Winged"

-- Mainline/TargetFrame.xml supplies the centered base and circular portrait.
-- Camelot/TargetFrameUtils.lua positions the visible ornaments relative to
-- the container's top right. These sizes are from UIUnitFrameBossC60.
local ornaments = {
    [(normal..gold):lower()]={suffix=gold,w=100,h=100,x=0,y=1},
    [(normal..winged):lower()]={suffix=winged,w=110,h=90,x=11,y=-4},
    [(normal..silver):lower()]={suffix=silver,w=110,h=89,x=8,y=-7},
}
local begin,watch,visible = art.observer("target",{
    normal, normal..gold, normal..winged, c60, c60..gold, c60..winged, rare..silver, rare..winged,
})
local masks = {"AddMaskTexture","RemoveMaskTexture"}

local function baseLayout(base,file)
    if file == 8036204 or file == 8036209 then
        if base == normal:lower() or base == c60:lower() then return c60,194,68 end
    elseif file == 4631591 or file == 4642466 then
        if base == normal:lower() then return normal,192,67 end
        if base == rare:lower() then return rare,192,67 end
    end
end

local function rect(region,x,y,w,h,scale)
    local rx,ry,rw,rh = region:GetRect()
    return near(region:GetEffectiveScale(),scale) and near(rx,x) and near(ry,y) and near(rw,w) and near(rh,h)
end

local function fillsOwner(container,owner)
    local n = container:GetNumPoints()
    if not A.finite(n) or n ~= 2 then return false end
    local top = art.point(container,1,"TOPLEFT",owner,"TOPLEFT",0,0) and 1 or 2
    return art.point(container,top,"TOPLEFT",owner,"TOPLEFT",0,0)
        and art.point(container,3-top,"BOTTOMRIGHT",owner,"BOTTOMRIGHT",0,0)
end

local function partVisible(region,dormant)
    if not dormant then return visible(region) end
    local shown=region:IsShown()
    return readable(shown) and shown and A.weatherRegionPainted(region)
end

local function maskedPortrait(portrait,mask)
    local count = portrait:GetNumMaskTextures()
    if not A.finite(count) or count ~= 1 then return false end
    local applied = portrait:GetMaskTexture(1)
    return readable(applied) and applied == mask and A.edgeAtlas(mask) == "circlemask"
end

local function originalPortrait(container,x,y,scale,dormant,skin)
    local portrait,mask = container.Portrait, container.PortraitMask
    if not watch(portrait,"Texture",container,"local",masks) or not partVisible(portrait,dormant)
        or not watch(mask,"MaskTexture",container,"local",art.textureChanges) or not partVisible(mask,dormant)
        or not maskedPortrait(portrait,mask) then return false end
    local size,dx,dy=58,-26,-19
    if skin then size,dx,dy=skin.portraitSize,skin.portraitX,skin.portraitY end
    local left,bottom=x+232+dx-size,y+100+dy-size
    if not rect(portrait,left,bottom,size,size,scale)
        or not art.anchored(portrait,"TOPRIGHT",container,"TOPRIGHT",dx,dy) then return false end
    local points = mask:GetNumPoints()
    return A.finite(points) and points == 2 and art.point(mask,1,"TOPLEFT",portrait,"TOPLEFT",0,-1)
        and art.point(mask,2,"BOTTOMRIGHT",portrait,"BOTTOMRIGHT",-1,0)
        and rect(mask,left,bottom,size-1,size-1,scale) and art.original(mask,size-1,size-1)
end

local function ornamentLayout(dragon,container,base,x,y,scale)
    local shown = dragon:IsShown()
    if not readable(shown) then return end
    if not shown then
        if base ~= rare then return base end
        return
    end
    local form = ornaments[A.edgeAtlas(dragon)]
    if not form or not visible(dragon) or not art.unmasked(dragon)
        or (form.suffix == silver and base ~= rare) or (form.suffix == gold and base == rare) then return end
    local file,info = art.sheet(dragon)
    if (file ~= 8244541 and file ~= 8244544) or not near(info.width,form.w) or not near(info.height,form.h)
        or not art.anchored(dragon,"TOPRIGHT",container,"TOPRIGHT",form.x,form.y)
        or not rect(dragon,x+232+form.x-form.w,y+100+form.y-form.h,form.w,form.h,scale)
        or not art.original(dragon,form.w,form.h) then return end
    return base..form.suffix
end

-- Auras use a 1 x 1 placeholder when empty. Only inspect the named native
-- regions on layout events. No unit aura enumeration or live collision tests.
local function present(region)
    -- Some layouts never create the optional cast bar or target of target.
    -- An existing but inaccessible region still needs the short contour.
    if readable(region) and region==nil then return false end
    if not A.availableWeatherRegion(region) then return end
    local shown=region:IsVisible()
    if readable(shown) then return not not shown end
end

local function occupied(owner,auras)
    if present(owner.spellbar)~=false or present(owner.totFrame)~=false then return true end
    if readable(owner.buffsOnTop) and owner.buffsOnTop==true then return false end
    local active=present(auras)
    if active~=true then return active==nil end
    local w,h=auras:GetSize()
    return not A.finite(w) or not A.finite(h) or w>1 or h>1
end

local function footMask(owner,auras,profile)
    local ok,busy=pcall(occupied,owner,auras)
    if not ok or busy then return profile.targetFoot end
end

local function watchFoot(owner,profile)
    local content=owner.TargetFrameContent
    local context=content and content.TargetFrameContentContextual
    local auras=context and context.Auras
    local function changed()
        local driver=A.profileRenderer
        if A.builtinWeatherTargetActive("target",c60) then
            driver:setClassMask("target",profile,footMask(owner,auras,profile))
        end
    end
    A.watchWeatherRegion("target",owner.spellbar,changed)
    A.watchWeatherRegion("target",owner.totFrame,changed)
    A.watchWeatherRegion("target",auras,changed)
    return footMask(owner,auras,profile)
end

function A.profileVisibilityChecks.target(parent,anchor,layout)
    local exists=UnitExists("target")
    if not readable(exists) or not exists then return false end
    local skin=art.targetSkin
    local custom=skin and layout==skin.id
    if not custom and not layout:find("UI-HUD-UnitFrame-Target-",1,true) then return true end
    if TargetFrame.TargetFrameContainer~=parent or parent.FrameTexture~=anchor then return false end
    local dragon=parent.BossPortraitFrameTexture
    local shown=dragon:IsShown()
    if not readable(shown) then return false end
    if custom then
        -- File-backed rims can both have a nil atlas. Recheck identity on
        -- notifications without measuring or anchoring anything in combat.
        local portrait,mask=parent.Portrait,parent.PortraitMask
        return not shown and skin.matches(anchor) and art.unmasked(anchor)
            and A.edgeVisible(portrait) and A.edgeVisible(mask) and maskedPortrait(portrait,mask)
    end
    local suffix=layout:match("(%-Boss%-.+)$")
    if not shown then return not suffix end
    local form=ornaments[A.edgeAtlas(dragon)]
    return form and form.suffix==suffix
end

local function resolve(_,layouts,prepare)
    if not begin() then return end
    local owner = TargetFrame
    if not watch(owner,"Button") or not readable(owner.unit) or owner.unit ~= "target" then return end
    local exists = UnitExists("target")
    if not readable(exists) then return end
    local dormant=prepare and not exists
    if not dormant and (not exists or not visible(owner)) then return end
    local container = owner.TargetFrameContainer
    if not watch(container,"Frame",owner,"local") or not partVisible(container,dormant) then return end
    -- Combat flashes are transient overlays, not a change to the frame art.
    local base,dragon = container.FrameTexture,container.BossPortraitFrameTexture
    if not watch(base,"Texture",container,"local",art.rimChanges or art.textureChanges) or not partVisible(base,dormant)
        or not watch(dragon,"Texture",container,"local",art.textureChanges) then return end
    if not art.unmasked(base) then return end
    local id,w,h,skin
    local dx,dy=0,0
    if art.targetSkin and layouts[c60] and art.targetSkin.matches(base) then
        local shown=dragon:IsShown()
        if not readable(shown) or shown then return end
        skin=art.targetSkin
        id,w,h,dx,dy=skin.id,skin.width,skin.height,skin.x,skin.y
    else
        local file,info = art.sheet(base)
        id,w,h = baseLayout(A.edgeAtlas(base),file)
        if not id or not near(info.width,w) or not near(info.height,h) or not art.original(base,w,h) then return end
    end
    local scale = owner:GetEffectiveScale()
    local x,y,ow,oh = owner:GetRect()
    if not A.finite(scale) or scale <= 0 or not A.finite(x) or not A.finite(y) or not near(ow,232) or not near(oh,100)
        or not fillsOwner(container,owner) or not rect(container,x,y,232,100,scale)
        or not near(base:GetEffectiveScale(),scale) or not art.anchored(base,"CENTER",container,"CENTER",dx,dy) then return end
    local aw,ah=art.unitRim(base,x+116+dx,y+50+dy,w,h,scale)
    if not aw or not originalPortrait(container,x,y,scale,dormant,skin) then return end
    if not skin then id = ornamentLayout(dragon,container,id,x,y,scale) end
    local profile=layouts[id]
    if skin and not profile then profile=skin.fit(layouts[c60]) end
    if not readable(profile) or not profile then return end
    local blocked=profile.targetFoot and watchFoot(owner,profile)
    return id,container,base,aw,ah,blocked,skin and profile or nil,dormant
end

A.registerBuiltinWeatherTarget("target",resolve)
