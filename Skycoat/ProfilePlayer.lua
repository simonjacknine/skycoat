local _, A = ...
local layout = "UI-HUD-UnitFrame-Player-PortraitOn"
local atlas = layout:lower()
local readable = A.readableProfileValue
local active = setmetatable({}, {__mode="k"})
local fadeRegions = {}
local visibleAlpha

function A.profileVisibilityChecks.player(parent,anchor,id)
    if id~=layout then return true end
    local vehicle=parent.VehicleFrameTexture:IsShown()
    local alternate=parent.AlternatePowerFrameTexture:IsShown()
    return PlayerFrame.PlayerFrameContainer==parent and parent.FrameTexture==anchor
        and readable(PlayerFrame.unit) and PlayerFrame.unit=="player"
        and readable(vehicle) and not vehicle and readable(alternate) and not alternate
end

local function changed(region)
    if active[region] and A.builtinWeatherTargetActive("player", layout) then
        A.weatherProfileChanged("player")
    end
end

local function alphaVisible(region)
    if not A.availableWeatherRegion(region) then return false end
    local getter = region.GetEffectiveAlpha or region.GetAlpha
    local ok, alpha = pcall(getter, region)
    return ok and A.finite(alpha) and alpha > .002
end

local function fade(region)
    if active[region] and A.builtinWeatherTargetActive("player", layout) then
        local visible = true
        for _, observed in ipairs(fadeRegions) do
            if not alphaVisible(observed) then visible = false; break end
        end
        if visible ~= visibleAlpha then
            visibleAlpha = visible
            A.weatherProfileChanged("player")
        end
    end
end

local alphaMethod = {"SetAlpha"}
local function watch(region, observeAlpha)
    if not A.availableWeatherRegion(region) then return false end
    active[region] = true
    A.watchWeatherRegion("player", region, changed)
    if observeAlpha then
        -- Frames expose effective alpha. Textures expose their own alpha.
        -- Rebind once when either crosses edgeVisible's visibility threshold.
        fadeRegions[#fadeRegions+1] = region
        visibleAlpha = visibleAlpha and alphaVisible(region)
        A.watchWeatherMethods("player", region, alphaMethod, fade)
    end
    return true
end

-- PlayerFrame_ToPlayerArt can replace the atlas on the same visible texture.
-- Skin and edit-mode changes may also transform it without hiding the button.
local artMethods = {"SetAtlas", "SetTexture", "SetColorTexture", "SetTexCoord", "SetRotation",
    "AddMaskTexture", "RemoveMaskTexture"}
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

local function near(a, b)
    return A.finite(a) and A.finite(b) and math.abs(a-b) < .01
end

-- Forever's Mainline/PlayerFrame.xml gives the button a 232 x 100 footprint.
-- Its all-points container centers the 198 x 71 portrait-on atlas. Camelot
-- changes the content inside this rim. Vehicle and alternate power replace it.
local function player()
    if not A.hasWeatherProfile("player", layout) then return end
    for region in pairs(active) do active[region] = nil end
    for i=#fadeRegions,1,-1 do fadeRegions[i] = nil end
    visibleAlpha = true
    local owner = PlayerFrame
    if not watch(owner, true) or not A.edgeVisible(owner) or owner:GetObjectType() ~= "Button" then return end
    local container = owner.PlayerFrameContainer
    if not watch(container, true) then return end
    A.watchWeatherMethods("player", container, placement, changed)
    if not A.edgeVisible(container) or not belongs(container, owner) then return end
    local art = container.FrameTexture
    if not watch(art, true) or art:GetObjectType() ~= "Texture" then return end
    A.watchWeatherMethods("player", art, placement, changed)
    A.watchWeatherMethods("player", art, artMethods, changed)
    if not A.edgeVisible(art) or not belongs(art, container) or A.edgeAtlas(art) ~= atlas then return end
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
    local ax,ay,aw,ah = art:GetRect()

    -- BBF snaps the rim to physical pixels. Allow one pixel at this scale.
    local function rimNear(a,b)
        if not art.bbfPixelRounded then return near(a,b) end
        return A.finite(a) and A.finite(b) and math.abs(a-b) <= 1/scale + .01
    end

    local info = C_Texture.GetAtlasInfo(layout)
    if not (near(w,232) and near(h,100) and near(cx,x) and near(cy,y) and near(cw,w) and near(ch,h)
        and readable(info) and info and near(info.width,198) and near(info.height,71)
        and rimNear(aw,info.width) and rimNear(ah,info.height) and rimNear(ax,x+(w-aw)/2) and rimNear(ay,y+(h-ah)/2)
        and art.GetTexCoord and A.originalEdgeUV(art,aw,ah)) then return end
    return layout, container, art, aw, ah
end

A.registerBuiltinWeatherTarget("player", player)
