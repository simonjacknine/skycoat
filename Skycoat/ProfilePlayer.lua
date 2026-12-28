local _, A = ...
local layout = "UI-HUD-UnitFrame-Player-PortraitOn"
local atlas = layout:lower()
local readable = A.readableProfileValue
local artwork = A.profileArtwork
local active = setmetatable({}, {__mode="k"})
local fadeRegions = {}
local visibleAlpha

local bbfPrefix="BetterBlizzFrames-Player-"
function A.profileVisibilityChecks.player(parent,anchor,id,profile)
    local bbf=artwork.bbf
    if bbf and profile and profile.bbfSpec then
        return bbf.visible("player",PlayerFrame,PlayerFrame.PlayerFrameContainer,parent,anchor,profile.bbfSpec)
    end
    local custom=bbf and id:sub(1,#bbfPrefix)==bbfPrefix
    if id~=layout and not custom then return true end
    local vehicle=parent.VehicleFrameTexture:IsShown()
    local alternate=parent.AlternatePowerFrameTexture:IsShown()
    return PlayerFrame.PlayerFrameContainer==parent and parent.FrameTexture==anchor
        and A.weatherRegionPainted(anchor)
        and readable(PlayerFrame.unit) and PlayerFrame.unit=="player"
        and readable(vehicle) and not vehicle and readable(alternate) and not alternate
        and (not custom or bbf.playerStyle(anchor)==id:sub(#bbfPrefix+1))
        and (not bbf or bbf.playerDragon(parent)==(profile and profile.dragon))
        and (not artwork.playerSkin or artwork.playerSkin(parent,anchor,custom))
end

local function changed(region)
    if active[region] and A.builtinWeatherTargetActive("player", layout) then
        A.weatherProfileChanged("player")
    end
end

local function alphaVisible(region)
    local ok,painted=pcall(A.weatherRegionPainted,region)
    return ok and painted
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

local alphaMethod = {"SetAlpha","SetVertexColor"}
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
local function player(_,layouts)
    if not A.hasWeatherProfile("player", layout) then return end
    for region in pairs(active) do active[region] = nil end
    for i=#fadeRegions,1,-1 do fadeRegions[i] = nil end
    visibleAlpha = true
    local owner = PlayerFrame
    if not watch(owner, true) or not A.edgeVisible(owner) or owner:GetObjectType() ~= "Button" then return end
    local container = owner.PlayerFrameContainer
    local bbf=artwork.bbf
    if bbf then
        if not readable(owner.unit) or owner.unit~="player" or not A.availableWeatherRegion(container) then return end
        local spec,profile=bbf.resolve("player",owner,container,layouts[layout])
        if spec==false then return end
        if spec then return bbfPrefix..spec.style,spec.parent,spec.anchor,spec.width,spec.height,nil,profile end
    end
    if not watch(container, true) then return end
    A.watchWeatherMethods("player", container, placement, changed)
    if not A.edgeVisible(container) or not belongs(container, owner) then return end
    local art = container.FrameTexture
    if not watch(art, true) or art:GetObjectType() ~= "Texture" then return end
    A.watchWeatherMethods("player", art, placement, changed)
    A.watchWeatherMethods("player", art, artwork.rimChanges or artwork.textureChanges, changed)
    if not A.edgeVisible(art) or not A.weatherRegionPainted(art) or not belongs(art, container) then return end
    local style
    if A.edgeAtlas(art)~=atlas then
        style=bbf and bbf.playerStyle(art)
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
    if artwork.playerSkin and not artwork.playerSkin(container,art,style,watch,changed,x,y,scale) then return end
    local aw,ah = artwork.unitRim(art,x+w/2,y+h/2,info.width,info.height,scale)
    if not aw or not art.GetTexCoord or not A.originalEdgeUV(art,aw,ah) then return end
    local dragon=bbf and bbf.playerDragon(container,true)
    if dragon==false then return end
    if style or dragon then
        local spec={style=style or "forever",width=198,height=71}
        if dragon then bbf.addDragon(spec,container,"player",dragon) end
        local fitted=bbf.fit("player",layouts[layout],spec)
        if not fitted then return end
        return style and bbfPrefix..style or layout,container,art,aw,ah,nil,fitted
    end
    return layout, container, art, aw, ah
end

A.registerBuiltinWeatherTarget("player", player)
