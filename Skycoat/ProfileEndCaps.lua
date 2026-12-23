local _, A = ...
local available, readable = A.availableWeatherRegion, A.readableProfileValue
local parent = {"SetParent"}
local placement = {"SetParent", "SetScale", "SetPoint", "SetAllPoints", "ClearAllPoints"}
local artwork = {"SetAtlas", "SetTexture", "SetColorTexture", "SetTexCoord", "SetRotation", "SetVertexOffset",
    "ClearVertexOffsets", "AddMaskTexture", "RemoveMaskTexture"}
local alpha = {"SetAlpha", "SetVertexColor"}

-- The C60 1x and 2x sheets reuse the retail atlas names. Their painted
-- silhouettes differ from retail's 178 x 167 tiles. Identify the sheet even
-- when MainActionBar:UpdateEndCaps passes the unsuffixed atlas to SetAtlas.
local function classicSheet(art)
    local file = art:GetTextureFileID()
    if not readable(file) then return false end
    if file == nil or file == 0 then
        local info = C_Texture.GetAtlasInfo(art:GetAtlas())
        if not readable(info) or not info then return false end
        file = info.file
    end
    return A.finite(file) and (file == 7948328 or file == 7948326)
end

local function near(a, b)
    return A.finite(a) and A.finite(b) and math.abs(a-b) < .01
end

local function attached(art, cap)
    local count = art:GetNumPoints()
    -- The XML Texture has no explicit Anchors. The rectangle check below
    -- also verifies the implicit all-points placement.
    if not A.finite(count) or count < 0 or count > 2 then return false end
    for i = 1, count do
        local _, relative = art:GetPoint(i)
        if not readable(relative) or relative ~= cap then return false end
    end
    return true
end

local function opaque(region,localOnly)
    if not available(region) then return false end
    local opacity = (not localOnly and region.GetEffectiveAlpha or region.GetAlpha)(region)
    if not A.finite(opacity) or opacity <= .002 then return false end
    if region.GetVertexColor then
        local _,_,_,vertex = region:GetVertexColor()
        return A.finite(vertex) and vertex > .002
    end
    return true
end

local function child(region, owner, prepare)
    return available(region) and rawequal(region:GetParent(), owner)
        and (A.edgeVisible(region) or prepare and A.transparentBar(region))
end

local function unwarped(art)
    local count = art:GetNumMaskTextures()
    if not A.finite(count) or count ~= 0 or not art.GetTexCoord or not A.originalEdgeUV(art,154,95) then return false end
    for i = 1, 4 do
        local x, y = art:GetVertexOffset(i)
        if not near(x,0) or not near(y,0) then return false end
    end
    return true
end

local function register(side)
    local key = "actioncap"..side:lower()
    local field = side.."EndCap"
    local forms, layouts = {}, {}
    for _, figure in ipairs({"Gryphon", "Wyvern"}) do
        local base = "UI-HUD-ActionBar-"..figure.."-"..side
        local id = base.."-C60"
        layouts[#layouts+1] = id
        for _, suffix in ipairs({"", "-2x", "-c60", "-c60-2x"}) do forms[base:lower()..suffix] = id end
    end
    local function interested()
        return A.builtinWeatherTargetActive(key,layouts[1]) or A.builtinWeatherTargetActive(key,layouts[2])
    end
    local observed = setmetatable({}, {__mode="k"})
    local function changed(region)
        if observed[region] ~= nil and interested() then A.weatherProfileChanged(key) end
    end
    local function faded(region)
        if observed[region] == nil or not interested() then return end
        if A.profileRenderer then A.profileRenderer:syncBarAlpha(key) end
        local ok, visible = pcall(opaque, region)
        visible = ok and visible
        if visible ~= observed[region] then
            observed[region] = visible
            A.weatherProfileChanged(key)
        end
    end
    local function watch(region, methods)
        if not available(region) then return end
        local ok, visible = pcall(opaque, region)
        observed[region] = ok and visible
        A.watchWeatherRegion(key,region,changed)
        if methods then A.watchWeatherMethods(key,region,methods,changed) end
        A.watchWeatherMethods(key,region,alpha,faded)
    end

    local function resolve(_,_,prepare)
        if not interested() then return end
        for region in pairs(observed) do observed[region] = nil end
        local bar = MainActionBar
        if not available(bar) then return end
        watch(bar)
        if not child(bar,UIParent,prepare) or A.specialActionMode() then return end
        local caps = bar.EndCaps
        watch(caps,parent)
        if not child(caps,bar,prepare) then return end
        local cap = caps[field]
        watch(cap,parent)
        if not child(cap,caps,prepare) then return end
        local transparent=prepare and A.transparentBar(cap)
        local selection = cap.Selection
        if not readable(selection) then return end
        if selection then
            watch(selection)
            if not available(selection) or selection:IsShown() ~= false then return end
        end
        local art = cap.Texture
        watch(art,placement)
        if not available(art) then return end
        A.watchWeatherMethods(key,art,artwork,changed)
        if not child(art,cap,transparent) or art:GetObjectType() ~= "Texture"
            or not (observed[art] or transparent and opaque(art,true)) then return end
        local id = forms[A.edgeAtlas(art)]
        if not id or not A.hasWeatherProfile(key,id) or not classicSheet(art) or not unwarped(art) then return end

        -- Camelot/MainMenuBarEndCaps.xml stretches each Texture across its
        -- independently positioned 154 x 95 frame. Moving the cap (including
        -- the right cap beside the bags) carries the overlay along with it.
        local cx,cy,cw,ch = cap:GetRect()
        local x,y,w,h = art:GetRect()
        local scale = cap:GetEffectiveScale()
        if not (A.finite(scale) and scale > 0 and near(scale,art:GetEffectiveScale()) and attached(art,cap)
            and near(cw,154) and near(ch,95) and near(x,cx) and near(y,cy) and near(w,cw) and near(h,ch)) then return end
        A.nativeBarHosts[cap]=true
        return id, cap, art, w, h, nil, nil, transparent and "transparent"
    end
    A.profileVisibilityChecks[key]=function(cap,anchor)
        return rawequal(MainActionBar.EndCaps[field],cap) and rawequal(cap.Texture,anchor)
            and not A.specialActionMode()
    end
    A.registerBuiltinWeatherTarget(key,resolve)
end

register("Left")
register("Right")
