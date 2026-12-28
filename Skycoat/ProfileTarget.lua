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

local function originalPortrait(container,x,y,scale,dormant)
    local portrait,mask = container.Portrait, container.PortraitMask
    if not watch(portrait,"Texture",container,"local",masks) or not partVisible(portrait,dormant)
        or not watch(mask,"MaskTexture",container,"local",art.textureChanges) or not partVisible(mask,dormant) then return false end
    local count = portrait:GetNumMaskTextures()
    if not A.finite(count) or count ~= 1 then return false end
    local applied = portrait:GetMaskTexture(1)
    if not readable(applied) or applied ~= mask or A.edgeAtlas(mask) ~= "circlemask" then return false end
    local points = mask:GetNumPoints()
    return rect(portrait,x+148,y+23,58,58,scale) and rect(mask,x+148,y+23,57,57,scale)
        and art.anchored(portrait,"TOPRIGHT",container,"TOPRIGHT",-26,-19)
        and A.finite(points) and points == 2 and art.point(mask,1,"TOPLEFT",portrait,"TOPLEFT",0,-1)
        and art.point(mask,2,"BOTTOMRIGHT",portrait,"BOTTOMRIGHT",-1,0) and art.original(mask,57,57)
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
    if not layout:find("UI-HUD-UnitFrame-Target-",1,true) then return true end
    if TargetFrame.TargetFrameContainer~=parent or parent.FrameTexture~=anchor then return false end
    local dragon=parent.BossPortraitFrameTexture
    local shown=dragon:IsShown()
    if not readable(shown) then return false end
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
    if not watch(base,"Texture",container,"local",art.textureChanges) or not partVisible(base,dormant)
        or not watch(dragon,"Texture",container,"local",art.textureChanges) then return end
    
        -- Forever BBF mirrors the player texture on ordinary targets, replacing
    -- the atlas. Fit the existing right-hand portrait palette to that rim.
    local ornate=dragon:IsShown()
    if base.bbfPlayerArt and layouts[c60] and readable(ornate) and not ornate
        and art.unmasked(base) and art.anchored(base,"CENTER",container,"CENTER",1,2) then
        local w,h=base:GetSize()
        if A.finite(w) and A.finite(h) and math.abs(w-198)<=2 and math.abs(h-71)<=2 then
            local profile=layouts[c60]
            local blocked=profile.targetFoot and watchFoot(owner,profile)
            return c60,container,base,w,h,blocked,nil,dormant
        end
    end
    
    local file,info = art.sheet(base)
    local id,w,h = baseLayout(A.edgeAtlas(base),file)
    if not id or not near(info.width,w) or not near(info.height,h)
        or not art.unmasked(base) or not art.original(base,w,h) then return end
    local scale = owner:GetEffectiveScale()
    local x,y,ow,oh = owner:GetRect()
    if not A.finite(scale) or scale <= 0 or not A.finite(x) or not A.finite(y) or not near(ow,232) or not near(oh,100)
        or not fillsOwner(container,owner) or not rect(container,x,y,232,100,scale) or not rect(base,x+(232-w)/2,y+(100-h)/2,w,h,scale)
        or not art.anchored(base,"CENTER",container,"CENTER",0,0)
        or not originalPortrait(container,x,y,scale,dormant) then return end
    id = ornamentLayout(dragon,container,id,x,y,scale)
    if id and A.hasWeatherProfile("target",id) then
        local profile=layouts[id]
        local blocked=profile.targetFoot and watchFoot(owner,profile)
        return id,container,base,w,h,blocked,nil,dormant
    end
end

A.registerBuiltinWeatherTarget("target",resolve)
