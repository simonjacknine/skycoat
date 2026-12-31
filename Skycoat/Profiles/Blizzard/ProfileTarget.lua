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
    [(normal..gold):lower()]={suffix=gold,contour="gold",w=100,h=100,x=0,y=1},
    [(normal..winged):lower()]={suffix=winged,contour="winged",w=110,h=90,x=11,y=-4},
    [(normal..silver):lower()]={suffix=silver,contour="silver",w=110,h=89,x=8,y=-7},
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

local function stockBase(region)
    local file,info=art.sheet(region)
    local id,w,h=baseLayout(A.edgeAtlas(region),file)
    if id and near(info.width,w) and near(info.height,h) and art.original(region,w,h) then
        return id,w,h
    end
end

-- Camelot checks boss status before rare classification. A rare boss
-- therefore keeps its rare base but uses the winged gold ornament.
local function contour(base,form)
    if base==rare then
        if form.suffix==winged then return "rareWinged" end
        if form.suffix==silver then return form.contour end
    elseif form.suffix~=silver then return form.contour end
end

local rect=art.rect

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

local function originalPortrait(container,x,y,scale,dormant,skin,parentOf)
    local portrait,mask = container.Portrait, container.PortraitMask
    local parent=container
    if parentOf then
        parent=parentOf(TargetFrame,container,portrait)
        if not parent then return false end
    end
    if not watch(portrait,"Texture",parent,"local",masks) then return false end
    -- A hidden parent also hides the portrait. Observe it first so a fade
    -- back in can wake the target without another target change.
    if parent~=container and (not watch(parent,"Frame",container,"local") or not partVisible(parent,dormant)
        or not rect(parent,x,y,232,100,scale)) then return false end
    if not partVisible(portrait,dormant)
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

local function originalDragon(dragon,form)
    local file,info=art.sheet(dragon)
    return (file==8244541 or file==8244544) and near(info.width,form.w) and near(info.height,form.h)
        and art.unmasked(dragon) and art.original(dragon,form.w,form.h)
end

-- A replacement rim can retain Blizzard's original NPC ornament. Validate
-- that texture independently, without relaxing the stock base/atlas pair.
local function originalOrnament(dragon,container,x,y,scale)
    local form=ornaments[A.edgeAtlas(dragon)]
    local parent=dragon:GetParent()
    if not form or not readable(parent) or parent~=container or not originalDragon(dragon,form) then return end
    if x and (not art.anchored(dragon,"TOPRIGHT",container,"TOPRIGHT",form.x,form.y)
        or not rect(dragon,x+232+form.x-form.w,y+100+form.y-form.h,form.w,form.h,scale)) then return end
    return form
end

local function ornamentLayout(dragon,container,base,x,y,scale)
    local shown = dragon:IsShown()
    if not readable(shown) then return end
    if not shown then
        if base ~= rare then return base end
        return
    end
    local form=originalOrnament(dragon,container,x,y,scale)
    if not form or not visible(dragon) or not contour(base,form) then return end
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
    local cast=present(owner.spellbar)
    if cast~=false then return cast and "cast bar" or "restricted lower edge" end
    local secondary=present(owner.totFrame)
    if secondary~=false then return secondary and "target of target" or "restricted lower edge" end
    if readable(owner.buffsOnTop) and owner.buffsOnTop==true then return false end
    local active=present(auras)
    if active==nil then return "restricted lower edge" end
    if not active then return end
    local w,h=auras:GetSize()
    if not A.finite(w) or not A.finite(h) then return "restricted lower edge" end
    if w>1 or h>1 then return "auras" end
end

-- HookScript persists through profile changes. A shared callback keeps
-- retired profiles and their foreign backing frames out of the hook closure.
local foot=setmetatable({}, {__mode="v"})
local function footMask(owner,auras,profile)
    local ok,reason=pcall(occupied,owner,auras)
    if not ok then reason="restricted lower edge" end
    foot.reason=reason
    if reason then return profile.targetFoot end
end

function A.targetFootReason(profile)
    if foot.profile==profile then return foot.reason end
end

local function footChanged(region)
    local owner,profile=foot.owner,foot.profile
    if not owner or not profile or not A.builtinWeatherTargetActive("target",c60) then return end
    if readable(foot.cast) and region==foot.cast or readable(foot.secondary) and region==foot.secondary
        or readable(foot.auras) and region==foot.auras then
        A.profileRenderer:setClassMask("target",profile,footMask(owner,foot.auras,profile))
    end
end

local function watchFoot(owner,profile)
    local content=owner.TargetFrameContent
    local context=content and content.TargetFrameContentContextual
    local auras=context and context.Auras
    foot.owner,foot.profile,foot.auras=owner,profile,auras
    foot.cast,foot.secondary=owner.spellbar,owner.totFrame
    A.watchWeatherRegion("target",foot.cast,footChanged)
    A.watchWeatherRegion("target",foot.secondary,footChanged)
    A.watchWeatherRegion("target",auras,footChanged)
    return footMask(owner,auras,profile)
end

-- Keep native measurements and the lower-edge exclusion mask identical
-- when an adapter reuses a Blizzard container or a prepared alternate.
local frame={layout=c60,watch=watch,ornamentLayout=ornamentLayout,maskedPortrait=maskedPortrait}
A.targetFrame=frame

function frame.visible(parent,anchor)
    local host=anchor:GetParent()
    return readable(host) and host==parent and TargetFrame.TargetFrameContainer==parent
        and parent.FrameTexture==anchor and A.weatherRegionPainted(anchor)
end

function frame.visibleOrnament(dragon,layout,shown,profile,anchor)
    if profile and profile.targetCanvas then
        -- Classification swaps can notify us between the two SetAtlas calls.
        -- Never accept a partially updated pair, even on a prepared panel.
        local base=stockBase(anchor)
        if (base~=c60 and base~=rare) or not art.unmasked(anchor) then return false end
        if not shown then return base==c60 and not profile.contourLayouts end
        if not profile.contourLayouts then return false end
        local form=originalOrnament(dragon,TargetFrame.TargetFrameContainer)
        local shape=form and contour(base,form)
        if not shape or not A.weatherRegionPainted(dragon) then return false end
        return profile.contourLayouts[shape]~=nil,shape
    end
    local suffix=layout:match("(%-Boss%-.+)$")
    if not shown then return not suffix end
    local form=ornaments[A.edgeAtlas(dragon)]
    return form and form.suffix==suffix
end

function frame.npcOrnament(dragon,container,measure,base)
    local x,y,scale
    if measure then
        x,y=container:GetRect()
        scale=container:GetEffectiveScale()
        if not A.finite(x) or not A.finite(y) or not A.finite(scale) then return false end
    end
    local form=originalOrnament(dragon,container,x,y,scale)
    if base then
        return (base==c60 or base==rare) and form and contour(base,form) or false
    end
    return form and form.contour or false
end

function frame.ornamentBox(name)
    for _,form in pairs(ornaments) do
        if form.contour==name then return form.x,form.y,form.w,form.h end
    end
end

frame.stockBase=stockBase

function A.profileVisibilityChecks.target(parent,anchor,layout,profile)
    local exists=UnitExists("target")
    if not readable(exists) or not exists then return false end
    if not layout:find("UI-HUD-UnitFrame-Target-",1,true) then return true end
    if not frame.visible(parent,anchor) or not maskedPortrait(parent.Portrait,parent.PortraitMask) then return false end
    local dragon=parent.BossPortraitFrameTexture
    local shown=dragon:IsShown()
    if not readable(shown) then return false end
    return frame.visibleOrnament(dragon,layout,shown,profile,anchor)
end

function frame.begin(prepare)
    if not begin() then return end
    local owner = TargetFrame
    if not watch(owner,"Button") or not readable(owner.unit) or owner.unit ~= "target" then return end
    local exists = UnitExists("target")
    if not readable(exists) then return end
    local dormant=prepare and not exists
    if not dormant and (not exists or not visible(owner)) then return end
    return owner,owner.TargetFrameContainer,dormant
end

function frame.rim(owner,container,dormant,skin)
    if not watch(container,"Frame",owner,"local") or not partVisible(container,dormant) then return end
    -- Combat flashes are transient overlays, not a change to the frame art.
    local base,dragon = container.FrameTexture,container.BossPortraitFrameTexture
    if not watch(base,"Texture",container,"local",skin and skin.rimChanges or art.textureChanges) or not partVisible(base,dormant)
        or not watch(dragon,"Texture",container,"local",art.textureChanges) then return end
    if not art.unmasked(base) then return end
    local id,w,h
    local dx,dy=0,0
    local skinID=skin and skin.matches(base)
    if skinID then
        id,w,h,dx,dy=skinID,skin.width,skin.height,skin.x,skin.y
    else
        id,w,h=stockBase(base)
        if not id then return end
    end
    local scale = owner:GetEffectiveScale()
    local x,y,ow,oh = owner:GetRect()
    if not A.finite(scale) or scale <= 0 or not A.finite(x) or not A.finite(y) or not near(ow,232) or not near(oh,100)
        or not fillsOwner(container,owner) or not rect(container,x,y,232,100,scale)
        or not near(base:GetEffectiveScale(),scale) or not art.anchored(base,"CENTER",container,"CENTER",dx,dy) then return end
    local aw,ah=art.unitRim(base,x+116+dx,y+50+dy,w,h,scale,skin and skin.tolerance(base,scale))
    if not aw or not originalPortrait(container,x,y,scale,dormant,skinID and skin,skin and skin.portraitParent) then return end
    -- Clearing a rare target may leave its last atlas on a hidden frame.
    -- Prepare both panels from the verified stock rim. Their first visible
    -- use still requires a complete, matching base and ornament.
    if dormant and id==rare then id=c60 end
    return id,base,dragon,aw,ah,x,y,scale,skinID
end

function frame.binding(owner,id,parent,anchor,w,h,profile,dormant,fitted,alternate)
    if profile.targetCanvas then w,h=profile.width,profile.height end
    local blocked=profile.targetFoot and watchFoot(owner,profile)
    return id,parent,anchor,w,h,blocked,fitted,dormant,alternate
end

local function resolve(_,layouts,prepare)
    local owner,container,dormant=frame.begin(prepare)
    if not owner then return end
    local id,base,dragon,w,h,x,y,scale=frame.rim(owner,container,dormant)
    if not id then return end
    if not dormant then id=ornamentLayout(dragon,container,id,x,y,scale) end
    local profile=layouts[id]
    if not readable(profile) or not profile then return end
    local alternate=prepare and layouts[profile.alternateLayout]
    return frame.binding(owner,id,container,base,w,h,profile,dormant,nil,alternate)
end

A.registerBuiltinWeatherTarget("target",resolve)
