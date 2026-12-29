local _, A = ...
local key = "minimap"
local fixed = "UI-HUD-Minimap-Frame"
local circle = fixed.."-Circle"
local pointer = fixed.."-Pointer"
local forms = {}
for _, suffix in ipairs({"", "-C60"}) do
    forms[(fixed..suffix):lower()] = {layout=fixed..suffix}
    forms[(pointer..suffix):lower()] = {layout=circle..suffix, ring=(circle..suffix):lower()}
end

local readable, available = A.readableProfileValue, A.availableWeatherRegion
local art = A.profileArtwork
local classic = {layout="BetterBlizzFrames-Minimap-Classic"}
art.classicMinimap = classic

local function interested()
    for _, form in pairs(forms) do
        if A.builtinWeatherTargetActive(key, form.layout) then return true end
    end
    return A.builtinWeatherTargetActive(key, classic.layout)
end

-- Only the currently named regions can wake this binding. A replaced region's
-- last layout signal can still release it before the next resolution.
local current, stationary = {}, nil
local function changed(region)
    if current[region] ~= nil and interested() and A.weatherProfileChanged then A.weatherProfileChanged(key) end
end
local configuration = {"UpdateMinimapConfig"}
local scales = {"SetScale", "SetParent"}
local placement = {"SetScale", "SetParent", "SetPoint", "SetAllPoints", "ClearAllPoints"}
local artwork = {"SetAtlas", "SetTexture", "SetColorTexture"}
local transforms = {"SetTexCoord", "SetRotation"}
local alpha = {"SetAlpha"}
local function visibleAlpha(region)
    if not available(region) then return false end
    local ok, value = pcall(region.GetEffectiveAlpha or region.GetAlpha, region)
    return ok and A.finite(value) and value > .002
end
local function faded(region)
    if current[region] == nil or not interested() then return end
    local visible = visibleAlpha(region)
    if visible ~= current[region] then
        current[region] = visible
        changed(region)
    end
end
local function transformed(region)
    if stationary == region then changed(region) end
end
local function watch(region, methods, ignoreLayout)
    if not available(region) then return end
    current[region] = true
    if methods and region.SetAlpha then
        current[region] = visibleAlpha(region)
        A.watchWeatherMethods(key, region, alpha, faded)
    end
    if not ignoreLayout then A.watchWeatherRegion(key, region, changed) end
    if methods then A.watchWeatherMethods(key, region, methods, changed) end
end

local function near(a, b, tolerance)
    return A.finite(a) and A.finite(b) and math.abs(a-b) <= tolerance
end
local function aligned(region, x, y, mapScale, size)
    local rx, ry = region:GetCenter()
    local w, h = region:GetSize()
    -- Pixel rounding of the 198-unit disc and 253-unit frame can differ.
    return near(w, size, .01) and near(h, size, .01) and near(region:GetEffectiveScale(), mapScale, .0001)
        and near(rx, x, .75/mapScale) and near(ry, y, .75/mapScale)
end
local function child(region, parent)
    return available(region) and rawequal(region:GetParent(), parent) and A.edgeVisible(region)
end
local function attached(region, owner, other)
    if not region.GetNumPoints then return true end
    local count = region:GetNumPoints()
    if not A.finite(count) or count < 1 then return false end
    for i = 1, count do
        local _, relative = region:GetPoint(i)
        if not readable(relative) or not relative or (relative ~= owner and relative ~= other) then return false end
    end
    return true
end
local function hidden(region)
    if not readable(region) then return false end
    if not region then return true end
    if not available(region) then return false end
    local shown = region:IsShown()
    return readable(shown) and shown == false
end

-- BBF 2.2.6 shared/classicMinimap.lua moves the compass to a masked frame.
-- The first published texture is the stationary border, even in rotate mode.
local beginClassic, observe, shown = art.observer(key, {classic.layout})
local function border()
    if not art.bbf or not readable(BBF) or type(BBF) ~= "table" then return end
    local textures = BBF.classicMinimapTextures
    if readable(textures) and type(textures) == "table" then return textures[1] end
end
function classic.matches(region, w, h, ...)
    local file = region:GetTextureFileID()
    return readable(file) and file == 136468 and A.weatherRegionPainted(region)
        and art.unmasked(region) and art.original(region, w, h, ...)
end
local function ringMatches(ring)
    return classic.matches(ring, 192, 192, .25, 1, .125, .875)
end
local function resolveClassic(map, ring)
    if not available(ring) then return end
    local skin = ring:GetParent()
    if not observe(ring, "Texture", skin, "local", art.textureChanges)
        or not observe(skin, "Frame", map, "local") or not shown(skin) or not shown(ring)
        or not ringMatches(ring) or not art.anchored(skin, "CENTER", map, "CENTER", 0, 0)
        or ring:GetNumPoints() ~= 2 or not art.point(ring, 1, "TOPLEFT", skin, "TOPLEFT", -8, -24)
        or not art.point(ring, 2, "BOTTOMRIGHT", skin, "BOTTOMRIGHT", -8, -24) then return end
    local w, h = map:GetSize()
    local scale = map:GetEffectiveScale()
    if not A.finite(scale) or scale <= 0 or not art.near(w, h) or w <= 0 then return end
    local sw, sh = skin:GetSize()
    local rw, rh = ring:GetSize()
    if not art.near(sw, 192) or not art.near(sh, 192) or not art.near(rw, 192) or not art.near(rh, 192)
        or not art.near(skin:GetEffectiveScale(), scale*w/140)
        or not art.near(ring:GetEffectiveScale(), skin:GetEffectiveScale()) then return end
    return classic.layout, skin, ring, 192, 192
end
function A.profileVisibilityChecks.minimap(skin, ring, layout)
    return layout ~= classic.layout or rawequal(ring, border()) and child(ring, skin) and ringMatches(ring)
end
local function classicChanged()
    if A.weatherProfileChanged and A.builtinWeatherTargetActive(key, classic.layout) then
        A.weatherProfileChanged(key)
    end
end
A.whenAddonLoaded("BetterBlizzFrames", function()
    A.watchWeatherMethods(key, BBF, {"ClassicMinimap"}, classicChanged)
    classicChanged()
end)

-- Mainline/Minimap.xml centers the disc and the two named artwork regions.
-- Camelot/Minimap.lua:UpdateMinimapConfig selects the displayed artwork and
-- sizes it from the atlas. UIMinimapC60 (8026705) has 253 x 253 frame tiles.
local function resolve()
    if not interested() then return end
    for region in pairs(current) do current[region] = nil end
    stationary = nil
    local cluster, map, host = MinimapCluster, Minimap, MinimapBackdrop
    local compass, underlay = MinimapCompassTexture, MinimapCompassTextureUnderlay
    if not available(cluster) then return end
    local container = cluster.MinimapContainer
    -- Buttons can change the cluster's outer bounds independently of the ring.
    watch(cluster, configuration, true)
    watch(container, scales)
    watch(map, scales)
    local ready = beginClassic()
    if not child(container, cluster) or not rawequal(container.Minimap, map)
        or not child(map, container) or map:GetObjectType() ~= "Minimap" then return end
    local round = not GetMinimapShape or GetMinimapShape() == "ROUND"
    local bbfRing = border()
    if not readable(bbfRing) then return end
    if bbfRing then
        if ready and round then return resolveClassic(map, bbfRing) end
        return
    end
    watch(host, placement)
    watch(compass, placement)
    watch(underlay, placement)
    A.watchWeatherMethods(key, compass, artwork, changed)
    A.watchWeatherMethods(key, underlay, artwork, changed)
    if not child(host, map) or not attached(host, map)
        or not child(compass, host) or compass:GetObjectType() ~= "Texture" or not attached(compass, map, host) then return end
    local overlay = host.StaticOverlayTexture
    watch(overlay)
    if not hidden(overlay) or not round then return end

    local form = forms[A.edgeAtlas(compass)]
    if not form or not A.hasWeatherProfile(key, form.layout) then return end
    local ring = compass
    if form.ring then
        -- The pointer sweeps around a stationary underlay. Only that underlay
        -- can anchor a separately authored rotating-map profile.
        if not child(underlay, host) or underlay:GetObjectType() ~= "Texture"
            or not attached(underlay, host, map) or A.edgeAtlas(underlay) ~= form.ring then return end
        ring = underlay
    elseif not hidden(underlay) then
        return
    end
    stationary = ring
    A.watchWeatherMethods(key, ring, transforms, transformed)

    local x, y = map:GetCenter()
    local mapScale = map:GetEffectiveScale()
    local w, h = map:GetSize()
    if not A.finite(mapScale) or mapScale <= 0 or not near(w, 198, .01) or not near(h, 198, .01)
        or not aligned(host, x, y, mapScale, 253) or not aligned(compass, x, y, mapScale, 253)
        or ring ~= compass and not aligned(ring, x, y, mapScale, 253) then return end
    local info = C_Texture.GetAtlasInfo(ring:GetAtlas())
    if not readable(info) or not info or not near(info.width, 253, .01) or not near(info.height, 253, .01)
        or not A.originalEdgeUV(ring, 253, 253) then return end
    return form.layout, host, ring, 253, 253
end

A.registerBuiltinWeatherTarget(key, resolve)
