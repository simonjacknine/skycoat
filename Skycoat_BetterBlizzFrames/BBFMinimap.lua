local _, A = ...
local bbf, art = A.bbf, A.profileArtwork
local readable, available = A.readableProfileValue, A.availableWeatherRegion
local layout = "BetterBlizzFrames-Minimap-Classic"
local header = layout.."-Header"

-- BBF 2.2.6 shared/classicMinimap.lua moves the compass to a masked frame.
-- The first published texture is the stationary border, even in rotate mode.
local begin, observe, shown, clear = art.observer("minimap", {"UI-HUD-Minimap-Frame"})
bbf.clearMap = clear
local function border()
    if not readable(BBF) then return false end
    if type(BBF) ~= "table" then return nil end
    local textures = BBF.classicMinimapTextures
    if not readable(textures) then return false end
    if type(textures) ~= "table" then return nil end
    local ring = textures[1]
    if not readable(ring) then return false end
    return ring
end

local function matches(region, w, h, ...)
    local file = region:GetTextureFileID()
    return readable(file) and file == 136468 and A.weatherRegionPainted(region)
        and art.unmasked(region) and art.original(region, w, h, ...)
end
local function ringMatches(ring)
    return matches(ring, 192, 192, .25, 1, .125, .875)
end
local function resolveMap()
    local ready = begin()
    local ring = border()
    -- An absent skin delegates to the stock compass. An unvalidated skin
    -- must never inherit the underlying compass's artwork.
    if ring == nil then return end
    local map, round = art.beginMinimap()
    if not ready or not round or not available(ring) then return false end
    local skin = ring:GetParent()
    if not observe(ring, "Texture", skin, "local", art.textureChanges)
        or not observe(skin, "Frame", map, "local") or not shown(skin) or not shown(ring)
        or not ringMatches(ring) or not art.anchored(skin, "CENTER", map, "CENTER", 0, 0)
        or ring:GetNumPoints() ~= 2 or not art.point(ring, 1, "TOPLEFT", skin, "TOPLEFT", -8, -24)
        or not art.point(ring, 2, "BOTTOMRIGHT", skin, "BOTTOMRIGHT", -8, -24) then return false end
    local w, h = map:GetSize()
    local scale = map:GetEffectiveScale()
    if not A.finite(scale) or scale <= 0 or not art.near(w, h) or w <= 0 then return false end
    local sw, sh = skin:GetSize()
    local rw, rh = ring:GetSize()
    if not art.near(sw, 192) or not art.near(sh, 192) or not art.near(rw, 192) or not art.near(rh, 192)
        or not art.near(skin:GetEffectiveScale(), scale*w/140)
        or not art.near(ring:GetEffectiveScale(), skin:GetEffectiveScale()) then return false end
    return layout, skin, ring, 192, 192
end
local function mapVisible(skin, ring)
    return rawequal(ring, border()) and available(ring) and rawequal(ring:GetParent(), skin)
        and A.edgeVisible(ring) and ringMatches(ring)
end

-- The cropped title can change scale and visibility independently of the ring.
local function headerMatches(bg)
    return matches(bg, 176, 28, .3125, 1, 0, .109375)
end
local function resolveHeader(_, _, _, ordered)
    if not A.builtinWeatherTargetActive("minimap") then return end
    if ordered then
        if A.boundLayout("minimap") ~= layout then return end
    elseif not border() or A.resolveLayout("minimap") ~= layout then
        return
    end
    local watch, visible, sized = art.beginMinimapHeader("ui-hud-minimap-header-button")
    if not watch or not readable(BBF) or type(BBF) ~= "table" then return false end
    local bg = BBF.classicMinimapHeader
    if not available(bg) then return false end
    local title, bar, label = bg:GetParent(), MinimapCluster.ZoneTextButton, MinimapZoneText
    local container = MinimapCluster.MinimapContainer
    if not watch(bg, "Texture", title, "local", art.textureChanges) or not visible(bg)
        or not watch(title, "Frame", container, "local") or not visible(title)
        or not watch(bar, "Button", title, "local") or not visible(bar)
        or not watch(label, "FontString", bar, "local") or not visible(label)
        or not headerMatches(bg) or not art.anchored(bg, "BOTTOM", title, "BOTTOM", 0, 0)
        -- BBF 2.2.5 centered the same 156-unit button using a left inset.
        or not (art.anchored(bar, "CENTER", bg, "CENTER", 0, 0)
            or art.anchored(bar, "LEFT", bg, "LEFT", 10, 0))
        or not art.anchored(label, "CENTER", bar, "CENTER", 0, 1) then return false end
    local _, _, _, _, offset = title:GetPoint(1)
    local scale = title:GetEffectiveScale()
    if not A.finite(offset) or offset <= 0 or not art.anchored(title, "BOTTOM", container, "CENTER", 0, offset)
        or not A.finite(scale) or scale <= 0 or not sized(title, 176, 28, scale)
        or not sized(bg, 176, 28, scale) or not sized(bar, 156, 12, scale)
        or not sized(label, 140, 12, scale) then return false end
    return header, title, bg, 176, 28
end
local function headerVisible(_, bg)
    return A.boundLayout("minimap") == layout and readable(BBF) and type(BBF) == "table"
        and rawequal(bg, BBF.classicMinimapHeader) and headerMatches(bg)
end

bbf.mapSurface = {id="minimap", resolve=resolveMap, visible=mapVisible}
bbf.headerSurface = {id="minimapHeader", resolve=resolveHeader, visible=headerVisible}

function bbf.bindMap(invalidate, watch)
    if readable(BBF) and type(BBF) == "table" then
        watch(BBF, {"ClassicMinimap"}, function() invalidate("minimap") end)
    end
end
