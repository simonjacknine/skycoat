local _, A = ...
local profiles, targets, builtins = {}, {}, {}
A.weatherTargets = targets

local function readable(value)
    if issecretvalue and issecretvalue(value) then return false end
    return type(value) ~= "table" or ((not issecrettable or not issecrettable(value))
        and (not canaccesstable or canaccesstable(value)))
end
A.readableProfileValue = readable
local function name(value)
    return readable(value) and type(value) == "string" and value ~= ""
end
local function changed(key, membershipChanged)
    if A.weatherProfileChanged then A.weatherProfileChanged(key, membershipChanged) end
end

function A.hasWeatherProfile(key, layout)
    local layouts = profiles[key]
    if not layouts then return false end
    if not layout then return true end
    local profile = layouts[layout]
    return readable(profile) and profile ~= nil
end

function A.builtinWeatherTargetActive(key, layout)
    local db = SkycoatDB
    if type(db) == "table" and (db.enabled == false or db[A.moduleSettingKey and A.moduleSettingKey(key) or key] == false) then
        return false
    end
    return builtins[key] ~= nil and targets[key] == builtins[key] and A.hasWeatherProfile(key, layout)
end

function A.registerBuiltinWeatherTarget(key, resolver)
    assert(name(key) and type(resolver) == "function", "invalid built-in profile resolver")
    local useBuiltin = targets[key] == builtins[key]
    builtins[key] = resolver
    if useBuiltin then
        local first = not targets[key]
        targets[key] = resolver
        changed(key, first)
    end
end

-- Issue #5 supplies the actual profile tables. A resolver names the layout it
-- sees, allowing its artwork to load independently of the UI or its adapter.
function A.registerWeatherProfile(key, layout, profile)
    if not name(key) or not name(layout) or not readable(profile)
        or (profile ~= nil and type(profile) ~= "table") then return end
    local layouts = profiles[key]
    if not layouts then
        if not profile then return end
        layouts = {}
        profiles[key] = layouts
    end
    if layouts[layout] == profile then return end
    layouts[layout] = profile
    if not next(layouts) then profiles[key] = nil end
    changed(key)
end

local xpLayout = "UI-HUD-ExperienceBar-Frame"
local xpSuffix = {FULL="", LEFT="-Left", RIGHT="-Right"}
local bar3Setting, bar4Setting = "PROXY_SHOW_ACTIONBAR_3", "PROXY_SHOW_ACTIONBAR_4"
local nativeXP
local watched = setmetatable({}, {__mode="kv"})

local function available(region)
    if not readable(region) or (type(region) ~= "table" and type(region) ~= "userdata") then return false end
    local forbidden = region.IsForbidden and region:IsForbidden()
    return readable(forbidden) and not forbidden
end

A.availableWeatherRegion = available

-- Register observers once. A replaced layout can update its callback, since
-- native script and secure method hooks last until the next UI reload.
local subscriptions = setmetatable({}, {__mode="k"})
local function subscribe(key, region, event, callback, script)
    local events = subscriptions[region]
    if not events then events = {}; subscriptions[region] = events end
    local owners = events[event]
    if not owners then
        owners = {}
        local function dispatch(self)
            for _, listener in pairs(owners) do listener(self) end
        end
        local ok
        if script then ok = pcall(region.HookScript, region, event, dispatch)
        else ok = pcall(hooksecurefunc, region, event, dispatch) end
        if not ok then return end
        events[event] = owners
    end
    owners[key] = callback
end

function A.watchWeatherMethods(key, region, methods, callback)
    if not hooksecurefunc or not available(region) then return end
    for _, method in ipairs(methods) do
        if type(region[method]) == "function" then subscribe(key, region, method, callback, false) end
    end
end

local layoutSignals = {
    OnShow={"Show","SetShown"}, OnHide={"Hide","SetShown"},
    OnSizeChanged={"SetSize","SetWidth","SetHeight"},
}
function A.watchWeatherRegion(key, region, callback)
    if not available(region) then return end
    for script, methods in pairs(layoutSignals) do
        local supported = region.HookScript and (not region.HasScript or region:HasScript(script))
        if readable(supported) and supported then subscribe(key, region, script, callback, true)
        else A.watchWeatherMethods(key, region, methods, callback) end
    end
end

local function xpHasArt()
    if targets.xp ~= nativeXP then return profiles.xp ~= nil end
    return A.hasWeatherProfile("xp", xpLayout) or A.hasWeatherProfile("xp", xpLayout .. "-Left")
        or A.hasWeatherProfile("xp", xpLayout .. "-Right")
end
local function xpBarsChanged()
    if xpHasArt() and (not SkycoatDB or (SkycoatDB.enabled ~= false and SkycoatDB.xp ~= false)) then
        changed("xp")
    end
end

local observedSettings
local function observeXPBars()
    if Settings and Settings.SetOnValueChangedCallback then
        if observedSettings ~= Settings then
            Settings.SetOnValueChangedCallback(bar3Setting, xpBarsChanged)
            Settings.SetOnValueChangedCallback(bar4Setting, xpBarsChanged)
            observedSettings = Settings
        end
    else
        -- Clients without the settings callbacks can still report bar visibility changes.
        A.watchWeatherRegion("xp", MultiBarBottomRight, xpBarsChanged)
        A.watchWeatherRegion("xp", MultiBarRight, xpBarsChanged)
    end
end

local function shownBar(bar)
    if not readable(bar) then return end
    if not bar then return false end
    if available(bar) then return bar:IsShown() end
end

-- Forever numbers the first optional bar as Bar 2. Bar 3 owns the right
-- half of the prepared rim and Bar 4 the left, even in an edited layout.
local function xpSpan()
    local bar3, bar4
    if Settings and Settings.GetValue then
        bar3, bar4 = Settings.GetValue(bar3Setting), Settings.GetValue(bar4Setting)
    elseif GetActionBarToggles then
        bar3, bar4 = select(2, GetActionBarToggles())
    else
        bar3, bar4 = shownBar(MultiBarBottomRight), shownBar(MultiBarRight)
    end
    if not readable(bar3) or type(bar3) ~= "boolean" or not readable(bar4) or type(bar4) ~= "boolean" then return end
    if bar3 and bar4 then return "COVERED" end
    if bar3 then return "LEFT" end
    if bar4 then return "RIGHT" end
    return "FULL"
end

function A.xpWeatherSpan()
    local ok, span = pcall(xpSpan)
    if ok then return span end
end

local function xpChanged(region)
    local container = watched[region]
    if targets.xp == nativeXP and container
        and (rawequal(container, MainStatusTrackingBarContainer) or rawequal(container, SecondaryStatusTrackingBarContainer)) then
        xpBarsChanged()
    end
end
local layoutScripts = {"OnShow", "OnHide", "OnSizeChanged"}
local fadeScripts = {"OnFinished"}
local function observe(region, container, scripts)
    if not available(region) or watched[region] then return end
    watched[region] = container
    if region.HookScript then
        for _, event in ipairs(scripts) do
            local supported = not region.HasScript or region:HasScript(event)
            if readable(supported) and supported then region:HookScript(event, xpChanged) end
        end
    end
    return true
end
local function observeXP(container)
    if not available(container) then return end
    if observe(container, container, layoutScripts) and hooksecurefunc and type(container.ApplyPendingBarToShow) == "function" then
        hooksecurefunc(container, "ApplyPendingBarToShow", xpChanged)
    end
    observe(container.FadeInAnimation, container, fadeScripts)
    observe(container.Selection, container, layoutScripts)
    observe(container.BarFrameTexture, container, layoutScripts)
    local index = StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum.Experience
    local bars = container.bars
    if A.finite(index) and readable(bars) and type(bars) == "table" then
        local track = bars[index]
        observe(track, container, layoutScripts)
        return track, index
    end
end

-- All three regions share the container's local units in the stock layout.
-- Pixel rounding in GetRect may introduce a small floating-point difference.
local function near(a, b)
    return A.finite(a) and A.finite(b) and math.abs(a-b) < .01
end
local function xpIn(container)
    local experience, index = observeXP(container)
    if not A.edgeVisible(container) or not container.GetShownBar then return end
    local selection = container.Selection
    if not readable(selection) then return end
    if selection then
        if not available(selection) then return end
        local shown = selection:IsShown()
        if not readable(shown) or shown ~= false then return end
    end
    local track, art = container:GetShownBar(), container.BarFrameTexture
    if not A.edgeVisible(track) or not readable(experience) or track ~= experience
        or not readable(track.barIndex) or track.barIndex ~= index or not readable(track.isExpBar) or track.isExpBar ~= true
        or not A.edgeVisible(art) or A.edgeAtlas(art) ~= "ui-hud-experiencebar-frame" then return end
    local trackParent, artParent = track:GetParent(), art:GetParent()
    if not readable(trackParent) or not readable(artParent)
        or trackParent ~= container or artParent ~= container then return end

    -- InitializeBars() sizes and anchors this track inside the container.
    -- The frame art uses useAtlasSize. A resized track, gamepad width, moved
    -- artwork, or a replacement skin needs its own registered layout.
    local x,y,w,h = container:GetRect()
    local tx,ty,tw,th = track:GetRect()
    local ax,ay,aw,ah = art:GetRect()
    local adjustment = STATUS_BAR_SIZE_ADJUSTMENT
    if not (A.finite(x) and A.finite(y) and A.finite(adjustment)
        and near(w, STATUS_BAR_CONTAINER_WIDTH) and near(h, STATUS_BAR_CONTAINER_HEIGHT)
        and near(tx, x+1) and near(ty, y+adjustment-1)
        and near(tw, w-adjustment) and near(th, h-adjustment)
        and A.finite(aw) and A.finite(ah)
        and near(ax, x+(w-aw)/2) and near(ay, y+(h-ah)/2)) then return end
    local scale = container:GetEffectiveScale()
    if not near(track:GetEffectiveScale(), scale) or not near(art:GetEffectiveScale(), scale) then return end
    local info = C_Texture.GetAtlasInfo(xpLayout)
    if not readable(info) or not info or not near(aw, info.width) or not near(ah, info.height) then return end
    return xpLayout, track, art, aw, ah
end

local xpKey, activeAdapters = {xp=true}, {}
local inspectingXP = false
local function xpClaimed()
    if A.uiAdapterKeys and A.inspectUI then
        if inspectingXP then return true end
        if not A.uiAdapterKeys(activeAdapters).xp then return false end
        -- In XP-only mode the old layout poller sleeps. Ask only active XP
        -- providers and only when a native profile is about to be bound.
        inspectingXP = true
        local ok, snapshot = pcall(A.inspectUI, xpKey)
        inspectingXP = false
        return not ok or not readable(snapshot) or not snapshot or snapshot.xp
    end
    local ui = A.runtime and A.runtime.uiSnapshot
    return ui and ui.xp
end
nativeXP = function()
    if not readable(FlareUI_XPBar) or FlareUI_XPBar or xpClaimed() then return end
    local main, secondary = MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer
    local ok, layout, parent, anchor, w, h = pcall(xpIn, main)
    if ok and layout then
        pcall(observeXP, secondary)
        return layout, parent, anchor, w, h
    end
    return xpIn(secondary)
end
A.registerBuiltinWeatherTarget("xp", nativeXP)

-- Providers return layout, parent frame, anchor region, width and height in
-- the parent's units. XP providers describe the full rim for every bar state.
-- Signal A.weatherProfileChanged(key) on local layout changes. Passing nil
-- releases the adapter and restores any native resolver.
function A.registerWeatherTarget(key, resolver)
    if not name(key) or not readable(resolver) or (resolver ~= nil and type(resolver) ~= "function") then return end
    resolver = resolver or builtins[key]
    if targets[key] == resolver then return end
    local membershipChanged = (targets[key] == nil) ~= (resolver == nil)
    targets[key] = resolver
    changed(key, membershipChanged)
end

local function resolve(key, resolver, layouts)
    local layout, parent, anchor, w, h, span
    if key == "xp" then
        if not xpHasArt() then return end
        observeXPBars()
        span = xpSpan()
        if not span or span == "COVERED" then return end
        if resolver == nativeXP and not A.hasWeatherProfile(key, xpLayout .. xpSuffix[span]) then return end
    end
    local claimed = false
    if resolver == builtins[key] and resolver ~= nativeXP and A.resolveSkinWeatherTarget then
        if A.hasUnmappedWeatherAdapter(key, A.profileSkinAdapters) then return end
        claimed, layout, parent, anchor, w, h = A.resolveSkinWeatherTarget(key)
        if not readable(claimed) then return end
    end
    if not claimed then
        if resolver == builtins[key] then layout, parent, anchor, w, h = resolver(key, layouts)
        else layout, parent, anchor, w, h = resolver(key) end
    end
    if not name(layout) then return end
    if span then layout = layout .. xpSuffix[span] end
    local profile = layouts[layout]
    if not readable(profile) or not profile or not readable(parent) or not A.edgeVisible(parent) or not parent.GetFrameLevel
        or not readable(anchor) or not A.edgeVisible(anchor) or not anchor.GetRect
        or not A.finite(w) or w <= 0 or not A.finite(h) or h <= 0 then return end
    if span and span ~= "FULL" then return parent, anchor, profile, w / 2, h, layout, span end
    return parent, anchor, profile, w, h, layout
end

function A.resolveWeatherProfile(key)
    if not name(key) or not profiles[key] or not targets[key] then return end
    local ok, parent, anchor, profile, w, h, layout, span = pcall(resolve, key, targets[key], profiles[key])
    if ok and parent then return parent, anchor, profile, w, h, layout, span end
end
