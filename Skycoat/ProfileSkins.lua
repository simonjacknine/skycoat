local _, A = ...
local active, daylightKeys = {}, {}
A.profileSkinAdapters = active

-- Skin loads and Blizzard layout events invalidate the same groups of surfaces.
local barKeys, unitKeys = {xp=true}, {player=true, target=true}
for _, group in ipairs({A.actionBarNames, A.actionCaps, A.actionUtilities}) do
    for key in pairs(group) do barKeys[key] = true end
end
A.barLayoutKeys, A.unitLayoutKeys = barKeys, unitKeys
local skinKeys = {minimap=true, tracker=true}
for key in pairs(unitKeys) do skinKeys[key] = true end
for key in pairs(barKeys) do skinKeys[key] = true end

-- DaylightUI loads its features separately. A global or a core addon alone
-- does not imply ownership of a surface. Remember both signals in either order.
local function watchAddon(name, keys, daylightModule)
    A.whenAddonLoaded(name, function()
        if daylightModule then
            -- Action bars can change the XP span without replacing its artwork.
            for key in pairs(keys) do
                if key ~= "xp" then daylightKeys[key] = true end
            end
        else
            active[name] = true
        end
        if A.onUIAdapterChanged then A.onUIAdapterChanged(keys) end
    end)
end
watchAddon("FlareUI", skinKeys)
watchAddon("DaylightUI", skinKeys)
watchAddon("DaylightUI_InfoPanel", {minimap=true}, true)
watchAddon("DaylightUI_UnitFrames", unitKeys, true)
watchAddon("DaylightUI_ActionBars", barKeys, true)
watchAddon("DaylightUI_Quests", {tracker=true}, true)

local flarePlayerID = "FlareUI-7.2.7-Player-Ring-Left"
local flareMapID = "FlareUI-7.2.7-Minimap-Bronze-244"
local dayPlayerID = "DaylightUI-2.6.3-Player-Portrait-Band"
local dayMapID = "DaylightUI-2.6.3-Minimap-Bare-Ring"
local flareRing = "interface\\addons\\flareui\\media\\frames\\ring"
local daylightMedia = "interface\\addons\\daylightui\\media\\"
local bronzeAtlas = "heavybronze-frame-basic"

-- Any unreadable ownership or artwork field suspends this key. In particular,
-- dropping a restricted skin's claim would accidentally enable native artwork.
local function checked(value)
    if not A.readableProfileValue(value) then error("restricted skin field") end
    return value
end

local function field(object, name)
    return object and checked(object[name])
end

local function region(value)
    if value ~= nil and (not A.availableWeatherRegion(value)
        or value.IsAnchoringSecret and checked(value:IsAnchoringSecret())) then error("inaccessible skin frame") end
    return value
end

local function parent(value)
    return value and checked(value:GetParent())
end

local function near(a, b)
    return A.finite(a) and A.finite(b) and math.abs(a-b) < .01
end

local function version(addon, expected)
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    return metadata and checked(metadata(addon, "Version")) == expected
end

local function signalPlayer()
    if A.builtinWeatherTargetActive("player") then A.weatherProfileChanged("player") end
end
local function signalMap()
    if A.builtinWeatherTargetActive("minimap") then A.weatherProfileChanged("minimap") end
end

local portraitCallbacks = setmetatable({}, {__mode="k"})
local function portraitChanged(unit)
    if not A.readableProfileValue(unit) then return end
    if unit == "player" then signalPlayer()
    elseif unit == "target" and A.builtinWeatherTargetActive("target") then A.weatherProfileChanged("target") end
end
local function flareRedrawn(f)
    if not A.readableProfileValue(f) then return end
    if rawequal(f, FlareUI_UF_Player) then signalPlayer()
    elseif rawequal(f, FlareUI_UF_Target) and A.builtinWeatherTargetActive("target") then A.weatherProfileChanged("target") end
end
local redraw = {"Redraw"}
local flareUnitChanges, flareMapChanges = {"Init","Refresh"}, {"Init","UpdateLayout"}
local dayChanges = {"Build","Refresh"}
local fadeChange, maskChange = {"SetMapFaded"}, {"PutMask"}
local masks = setmetatable({}, {__mode="k"})

-- Both suites check their mask during opacity animation. Wake the driver
-- only when the applied value changes.
local function listenMapChange(map, methods, name)
    if not map or not hooksecurefunc or masks[map] or not field(map,methods[1]) then return end
    local previous = field(map,name)
    A.watchWeatherMethods("minimap", map, methods, function()
        if not A.readableProfileValue(map) then return end
        local current = map[name]
        if not A.readableProfileValue(current) then current = false end
        if current ~= previous then previous = current; signalMap() end
    end)
    masks[map] = true
end

local current = {}
local function paintedOpacity(object)
    if not A.availableWeatherRegion(object) then return false end
    local alpha = object:GetAlpha()
    if object.GetVertexColor and A.finite(alpha) and alpha > .002 then
        local _,_,_,vertex = object:GetVertexColor()
        return A.finite(vertex) and vertex > .002
    end
    return A.finite(alpha) and alpha > .002
end
local function opacityChanged(key, object)
    local previous = current[key][object]
    if previous == nil or not A.builtinWeatherTargetActive(key) then return end
    local ok, opaque = pcall(paintedOpacity, object)
    opaque = ok and opaque
    if previous ~= opaque then
        current[key][object] = opaque
        A.weatherProfileChanged(key)
    end
end
-- Keep permanent hooks passive as soon as the source or active resolver changes.
local callbacks = {}
local function callback(key)
    if not callbacks[key] then
        local signal = function()
            if A.builtinWeatherTargetActive(key) then A.weatherProfileChanged(key) end
        end
        callbacks[key] = {signal=signal, watching=function(object)
            return current[key][object] ~= nil and A.builtinWeatherTargetActive(key)
        end, changed=function(object)
            if current[key][object] ~= nil then signal() end
        end, faded=function(object) opacityChanged(key,object) end}
        current[key] = {}
    end
    return callbacks[key]
end
local alpha = {"SetAlpha","SetVertexColor"}
local placement = {"SetParent","SetScale","SetPoint","SetAllPoints","ClearAllPoints"}
local artwork = {"SetAtlas","SetTexture","SetColorTexture","SetTexCoord","SetRotation","SetVertexOffset","ClearVertexOffsets","AddMaskTexture","RemoveMaskTexture"}
local function watch(key, object, painted)
    if object then
        current[key][object] = true
        local cb = callback(key)
        A.watchWeatherRegion(key, object, cb.changed)
        A.watchWeatherMethods(key, object, placement, cb.changed)
        if painted then A.watchWeatherMethods(key, object, artwork, cb.changed) end
        if object.SetAlpha or object.SetVertexColor then
            current[key][object] = paintedOpacity(object)
            A.watchWeatherMethods(key, object, alpha, cb.faded)
        end
    end
    return object
end

local function visible(object)
    if not object or not checked(object:IsVisible()) then return false end
    local alpha
    if object.GetEffectiveAlpha then
        alpha = checked(object:GetEffectiveAlpha())
    else
        alpha = checked(object:GetAlpha())
        if not visible(region(parent(object))) then return false end
    end
    if not A.finite(alpha) then error("unavailable skin opacity") end
    return alpha > .002
end

local function child(key, object, name, painted)
    return watch(key, region(field(object, name)), painted)
end

-- Compare rectangles in the parent frame's local units. All of these pieces
-- inherit its effective scale in the pinned layouts.
local function rect(object, host)
    local scale = host:GetEffectiveScale()
    if not A.finite(scale) or scale <= 0 or not near(object:GetEffectiveScale(),scale) then error("skin scale changed") end
    local x,y,w,h = object:GetRect()
    if not (A.finite(x) and A.finite(y) and A.finite(w) and A.finite(h) and w > 0 and h > 0) then
        error("unavailable skin size")
    end
    return x+w/2, y+h/2, w, h
end

local function attached(object, relative)
    if not object then return false end
    local count = object:GetNumPoints()
    if not A.finite(count) or count < 1 or count > 2 then return false end
    for i = 1, count do
        local _, to = object:GetPoint(i)
        if checked(to) ~= relative then return false end
    end
    return true
end

local function cleanTexture(art)
    if not visible(art) or checked(art:GetNumMaskTextures()) ~= 0 or checked(art:GetRotation()) ~= 0 then return false end
    if art.GetVertexOffset then
        for i=1,4 do
            local x,y = art:GetVertexOffset(i)
            if not near(x,0) or not near(y,0) then return false end
        end
    end
    local _,_,_,alpha = art:GetVertexColor()
    return A.finite(alpha) and alpha > .002
end

local function matches(a, b)
    return A.finite(a) and A.finite(b) and math.abs(a-b) < .00001
end
local function uv(art, left, top, right, bottom)
    local ax,ay,bx,by,cx,cy,dx,dy = art:GetTexCoord()
    return matches(ax,left) and matches(ay,top) and matches(bx,left) and matches(by,bottom)
        and matches(cx,right) and matches(cy,top) and matches(dx,right) and matches(dy,bottom)
end

local function image(art, path, mirror)
    if not cleanTexture(art) or checked(art:GetAtlas()) then return false end
    local file = checked(art:GetTextureFilePath())
    if type(file) ~= "string" then return false end
    file = file:lower():gsub("/", "\\")
    return (file == path or path == flareRing and file == path..".tga")
        and uv(art, mirror and 1 or 0, 0, mirror and 0 or 1, 1)
end

-- Each portrait profile is for the named texture's entire transparent canvas.
local function roundCanvas(id, host, reference, art, ratio)
    local x,y,w,h = rect(reference, host)
    local ax,ay,aw,ah = rect(art, host)
    if near(w,h) and near(aw,ah) and near(x,ax) and near(y,ay) and near(w,aw*ratio) then
        return id, host, art, aw, ah
    end
end

-- FlareUI 7.2.7, Modules/UnitFramesRing.lua, Ring.Layout and LayoutLevel.
-- Its left-hand ring is mirrored. The level disc cuts a hole in the canvas.
local function flareUnit(f, key)
    local player = key == "player"
    local id = player and flarePlayerID or "FlareUI-7.2.7-Target-Ring-Right"
    if not A.hasWeatherProfile(key, id) or not version("FlareUI", "7.2.7") then return end
    if not player and (not UnitExists or not checked(UnitExists("target"))) then return end
    if not visible(f) or f ~= checked(_G[player and "FlareUI_UF_Player" or "FlareUI_UF_Target"]) or checked(f.fuiUnit) ~= key or checked(f.fuiSample)
        or visible(child(key, f, "PlateFrame")) then return end
    local ring = child(key, f, "RingFrame")
    if parent(ring) ~= f or not attached(ring,f) or not visible(ring) or checked(ring.discHoleOn) or visible(child(key,ring,"Disc")) then return end
    if not player and (visible(child(key,ring,"Boss")) or field(field(f,"FUIDragon"),"kind")
        or visible(child(key,f,"PvPIcon"))) then return end
    local centre, art = child(key,ring,"Centre"), child(key,ring,"Art",true)
    if parent(art) ~= ring or parent(centre) ~= ring or not visible(centre) or not attached(centre,ring)
        or not attached(art,centre) or not image(art,flareRing,player) then return end
    return roundCanvas(id, ring, centre, art, 61.8/128)
end

-- FlareUI 7.2.7, Modules/Minimap.lua, ArtBox / ApplyBorder. A 244-square
-- Headerless backing extends 9/7 left/right and 11/8 top/bottom into the atlas.
local function flareMap(mm)
    if not A.hasWeatherProfile("minimap", flareMapID) or not version("FlareUI", "7.2.7") then return end
    local cluster, map = region(checked(MinimapCluster)), region(checked(Minimap))
    if not (cluster and map) or parent(map) ~= field(cluster,"MinimapContainer") or not visible(map)
        or checked(mm.mapFaded) or checked(mm.IsSquare()) ~= true then return end
    local frame = child("minimap",mm,"Frame")
    local border, above = child("minimap",mm,"Border"), child("minimap",mm,"BorderAbove")
    if not visible(frame) or parent(frame) ~= cluster or parent(border) ~= frame or parent(above) ~= frame then return end
    local art = child("minimap",above,"Bronze",true)
    if parent(art) ~= above or not attached(art,border) or not attached(border,frame) or not attached(above,frame)
        or A.edgeAtlas(art) ~= bronzeAtlas or not cleanTexture(art)
        or visible(child("minimap",above,"Flare")) or visible(child("minimap",border,"TopEdge")) then return end
    local info = checked(C_Texture.GetAtlasInfo(bronzeAtlas))
    if not info or not uv(art,info.leftTexCoord,info.topTexCoord,info.rightTexCoord,info.bottomTexCoord) then return end
    local x,y,w,h = rect(frame, above)
    local bx,by,bw,bh = rect(border, above)
    local ax,ay,aw,ah = rect(art, above)
    local mx,my,mw,mh = rect(map, above)
    if near(w,244) and near(h,244) and near(bx,x) and near(by,y) and near(bw,w) and near(bh,h)
        and near(mx,x) and near(my,y) and near(mw,236) and near(mh,236)
        and near(ax,x-1) and near(ay,y+1.5) and near(aw,260) and near(ah,263) then
        return flareMapID, above, art, aw, ah
    end
end

-- DaylightUI 2.6.3, DaylightUI_UnitFrames/UnitFrames.lua, CreatePortrait,
-- LayoutPortrait and RingFiles. Socket, flat, custom and detached bands have
-- different artwork or parents.
local function dayUnit(f, key)
    local player = key == "player"
    local id = player and dayPlayerID or "DaylightUI-2.6.3-Target-Portrait-Band"
    if not A.hasWeatherProfile(key, id) or not version("DaylightUI", "2.6.3") then return end
    if not player and (not UnitExists or not checked(UnitExists("target"))) then return end
    if not visible(f) or f ~= checked(_G[player and "DaylightUIFrame_player" or "DaylightUIFrame_target"]) or checked(f.unitToken) ~= key
        or checked(f.test) or checked(f.portraitFree) or checked(f.portraitEdge) ~= (player and "LEFT" or "RIGHT") then return end
    local portrait = child(key,f,"portrait")
    if parent(portrait) ~= f or not attached(portrait,f) or not visible(portrait) or checked(portrait.shapeArt) or checked(portrait.flatOn)
        or visible(child(key,portrait,"elite")) then return end
    local top, art = child(key,portrait,"top"), child(key,portrait,"ringArt",true)
    if parent(top) ~= portrait or parent(art) ~= top or art ~= checked(portrait.ring) or not attached(top,portrait) or not attached(art,portrait)
        or not image(art,daylightMedia.."portrait-band.png",false) then return end
    return roundCanvas(id, top, portrait, art, .60)
end

-- DaylightUI_InfoPanel/Minimap.lua, Ring / PaintRing / PutMask. The map can
-- temporarily retain its old panel shell or be using the erase mask.
local function dayMap(ns)
    if not ns or not A.hasWeatherProfile("minimap", dayMapID) or not version("DaylightUI", "2.6.3") then return end
    local panel, mm = field(ns,"Panel"), field(ns,"Minimap")
    local map = region(checked(Minimap))
    local mask = field(mm,"maskSet")
    if not visible(map) or parent(map) ~= field(panel,"mapArea") or field(panel,"bare") ~= true
        or field(mm,"areasAway") or type(mask) ~= "string" or mask:lower() ~= daylightMedia.."mask-map-round.png" then return end
    local container = child("minimap",panel,"panel")
    if not container then return end
    local style = field(checked(DaylightUI),"Style")
    local shell = watch("minimap",region(checked(style.GetShell(container))))
    if visible(shell) then return end
    local ring = child("minimap",mm,"ring")
    local art = child("minimap",ring,"tex",true)
    if parent(ring) ~= map or parent(art) ~= ring or not attached(ring,map) or not attached(art,ring)
        or not image(art,daylightMedia.."map-ring.png",false) then return end
    return roundCanvas(dayMapID, ring, map, art, 1)
end

local function flareOwner(key)
    local ui = checked(FlareUI)
    -- A replacement XP bar can already exist while FlareUI's API is absent.
    if not ui and key ~= "xp" then return end
    if key ~= "player" and key ~= "target" and key ~= "minimap" then
        if A.skinSurfaceOwners then return A.skinSurfaceOwners.flare(key,ui) end
    elseif key == "minimap" then
        local mm = field(ui,"Minimap")
        A.watchWeatherMethods(key, mm, flareMapChanges, signalMap)
        listenMapChange(mm, fadeChange, "mapFaded")
        if field(mm,"initialized") or field(mm,"Frame") then return flareMap, mm end
    else
        local api = checked(FlareUI_UnitFramesAPI)
        if field(api,"RegisterCallback") and not portraitCallbacks[api] then
            api:RegisterCallback(A, portraitChanged)
            portraitCallbacks[api] = true
        end
        local uf = field(ui,"UnitFrames")
        A.watchWeatherMethods(key, uf, flareUnitChanges, callback(key).signal)
        A.watchWeatherMethods("unit-skin-redraw", uf, redraw, flareRedrawn)
        local f = field(api,"GetFrame") and checked(api:GetFrame(key))
        if f or checked(_G[key == "player" and "FlareUI_UF_Player" or "FlareUI_UF_Target"]) then return flareUnit, watch(key,region(f)) end
        if field(region(checked(_G[key == "player" and "PlayerFrame" or "TargetFrame"])), "FlareUI_Hidden") then return flareUnit end
    end
end

local function dayOwner(key)
    local ui = checked(DaylightUI)
    if not ui then return end
    if key ~= "player" and key ~= "target" and key ~= "minimap" then
        if A.skinSurfaceOwners then return A.skinSurfaceOwners.day(key,ui) end
        return
    end
    local mod = checked(ui:GetModule(key ~= "minimap" and "UnitFrames" or "InfoPanel"))
    if not mod then return end
    local ns, db = field(mod,"ns"), field(mod,"db")
    A.watchWeatherMethods(key, ns, dayChanges, callback(key).signal)
    if key ~= "minimap" then
        if checked(mod.enabled) and field(field(db,key),"enabled") then
            return dayUnit, watch(key,region(field(field(ns,"frames"),key)))
        end
        local blizzard = field(ns,"Blizzard")
        if blizzard then
            local home = parent(region(checked(_G[key == "player" and "PlayerFrame" or "TargetFrame"])))
            if home and (home == checked(blizzard.hiddenParent) or home == checked(blizzard.veil)) then return dayUnit end
        end
    else
        local panel, mm = field(ns,"Panel"), field(ns,"Minimap")
        listenMapChange(mm, maskChange, "maskSet")
        local cfg = field(mm,"cfg")
        if checked(mod.enabled) and (field(cfg,"enabled") or field(field(db,"map"),"enabled")) then
            return dayMap, field(cfg,"enabled") and ns or nil
        end
        local area = field(panel,"mapArea")
        if area and parent(region(checked(Minimap))) == area then return dayMap end
    end
end

local function resolve(key,span)
    callback(key)
    for object in pairs(current[key]) do current[key][object] = nil end
    local flare, flareState, day, dayState
    if active.FlareUI then flare, flareState = flareOwner(key) end
    if active.DaylightUI and daylightKeys[key] then day, dayState = dayOwner(key) end
    if flare and day then return true end
    if flare then return true, flare(flareState,key,span) end
    if day then return true, day(dayState,key,span) end
    return false
end

function A.resolveSkinWeatherTarget(key,span)
    if not active.FlareUI and not (active.DaylightUI and daylightKeys[key]) then return false end
    if key ~= "player" and key ~= "minimap" and key ~= "target"
        and (not A.skinSurfaceOwners or not A.skinSurfaceOwners.keys[key]) then return false end
    local ok, claimed, id, host, anchor, w, h = pcall(resolve, key, span)
    if not ok then return true end
    return claimed, id, host, anchor, w, h
end

-- Named skin surfaces share the same access checks and event subscriptions.
A.skinSurface = {checked=checked, field=field, region=region, parent=parent, near=near, version=version,
    callback=callback, watch=watch, visible=visible, child=child, rect=rect, attached=attached,
    cleanTexture=cleanTexture, uv=uv, image=image}
