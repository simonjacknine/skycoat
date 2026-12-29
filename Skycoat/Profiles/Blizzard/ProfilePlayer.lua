local _, A = ...
local layout = "UI-HUD-UnitFrame-Player-PortraitOn"
local atlas = layout:lower()
local readable = A.readableProfileValue
local artwork = A.profileArtwork
local active = setmetatable({}, {__mode="k"})
local visibleAlpha

-- Native and adapted layouts share the same owner and replacement guards.
-- Skin-specific checks are passed per resolution, never installed on the artwork.
local frame={layout=layout}
A.playerFrame=frame

function frame.visible(parent,anchor)
    local vehicle=parent.VehicleFrameTexture:IsShown()
    local alternate=parent.AlternatePowerFrameTexture:IsShown()
    return PlayerFrame.PlayerFrameContainer==parent and parent.FrameTexture==anchor
        and A.weatherRegionPainted(anchor)
        and readable(PlayerFrame.unit) and PlayerFrame.unit=="player"
        and readable(vehicle) and not vehicle and readable(alternate) and not alternate
end

function A.profileVisibilityChecks.player(parent,anchor,id)
    return id~=layout or frame.visible(parent,anchor)
end

local function changed(region)
    if active[region]~=nil and A.builtinWeatherTargetActive("player", layout) then
        A.weatherProfileChanged("player")
    end
end

local function watchShape(region,methods)
    A.watchWeatherMethods("player",region,methods,changed)
end

local function alphaVisible(region)
    local ok,painted=pcall(A.weatherRegionPainted,region)
    return ok and painted
end

local function fade(region)
    if active[region] and A.builtinWeatherTargetActive("player", layout) then
        local visible = true
        for observed, includeAlpha in pairs(active) do
            if includeAlpha and not alphaVisible(observed) then visible = false; break end
        end
        if visible ~= visibleAlpha then
            visibleAlpha = visible
            A.weatherProfileChanged("player")
        end
    end
end

local alphaMethod = {"SetAlpha","SetVertexColor"}
local function watch(region, observeAlpha)
    if not A.availableWeatherRegion(region) then return false end
    active[region] = observeAlpha==true
    A.watchWeatherRegion("player", region, changed)
    if observeAlpha then
        -- Frames expose effective alpha. Textures expose their own alpha.
        -- Rebind once when either crosses edgeVisible's visibility threshold.
        visibleAlpha = visibleAlpha and alphaVisible(region)
        A.watchWeatherMethods("player", region, alphaMethod, fade)
    end
    return true
end

-- PlayerFrame_ToPlayerArt can replace the atlas on the same visible texture.
-- Skin and edit-mode changes may also transform it without hiding the button.
local placement = {"SetPoint", "SetAllPoints", "ClearAllPoints", "SetParent", "SetScale"}

local function belongs(region, parent)
    local actual = region:GetParent()
    return readable(actual) and actual == parent
end

local function hiddenVariant(region, container)
    if not watch(region) or not belongs(region, container) then return false end
    local shown = region:IsShown()
    return readable(shown) and shown == false
end

local near = artwork.near

-- Forever's Mainline/PlayerFrame.xml gives the button a 232 x 100 footprint.
-- Its all-points container centers the 198 x 71 portrait-on atlas. Camelot
-- changes the content inside this rim. Vehicle and alternate power replace it.
function frame.begin()
    if (InCombatLockdown and InCombatLockdown()) or not A.hasWeatherProfile("player", layout) then return end
    for region in pairs(active) do active[region] = nil end
    visibleAlpha = true
    local owner = PlayerFrame
    if not watch(owner, true) or not A.edgeVisible(owner) or owner:GetObjectType() ~= "Button" then return end
    return owner,owner.PlayerFrameContainer
end

function frame.rim(owner,container,skin)
    if not watch(container, true) then return end
    A.watchWeatherMethods("player", container, placement, changed)
    if not A.edgeVisible(container) or not belongs(container, owner) then return end
    local art = container.FrameTexture
    if not watch(art, true) or art:GetObjectType() ~= "Texture" then return end
    A.watchWeatherMethods("player", art, placement, changed)
    A.watchWeatherMethods("player", art, skin and skin.rimChanges or artwork.textureChanges, changed)
    if not A.edgeVisible(art) or not A.weatherRegionPainted(art) or not belongs(art, container) then return end
    local style
    if A.edgeAtlas(art)~=atlas then
        style=skin and skin.identify(art)
        if not style then return end
    end
    -- The portrait has a mask. Its surrounding frame texture has none.
    if art.GetNumMaskTextures then
        local count = art:GetNumMaskTextures()
        if not A.finite(count) or count ~= 0 then return end
    end
    if not readable(owner.unit) or owner.unit ~= "player"
        or not hiddenVariant(container.VehicleFrameTexture, container)
        or not hiddenVariant(container.AlternatePowerFrameTexture, container) then return end

    local scale = owner:GetEffectiveScale()
    local containerScale, artScale = container:GetEffectiveScale(), art:GetEffectiveScale()
    if not A.finite(scale) or scale <= 0 or not A.finite(containerScale) or containerScale ~= scale
        or not A.finite(artScale) or artScale ~= scale then return end
    local x,y,w,h = owner:GetRect()
    local cx,cy,cw,ch = container:GetRect()
    local info = C_Texture.GetAtlasInfo(layout)
    if not (near(w,232) and near(h,100) and near(cx,x) and near(cy,y) and near(cw,w) and near(ch,h)
        and readable(info) and info and near(info.width,198) and near(info.height,71)) then return end
    if skin and not skin.portrait(container,art,style,watch,watchShape,x,y,scale) then return end
    local aw,ah = artwork.unitRim(art,x+w/2,y+h/2,info.width,info.height,scale,
        skin and skin.tolerance(art,scale))
    if not aw or not art.GetTexCoord or not A.originalEdgeUV(art,aw,ah) then return end
    return art,aw,ah,style
end

local function player()
    local owner,container=frame.begin()
    if not owner then return end
    local rim,aw,ah=frame.rim(owner,container)
    if rim then return layout,container,rim,aw,ah end
end

A.registerBuiltinWeatherTarget("player",player)
