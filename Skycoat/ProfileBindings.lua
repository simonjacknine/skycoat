local _, A = ...
local profiles, targets, builtins = {}, {}, {}
A.weatherTargets = targets
-- Keep the entire native action-bar stack, including the independent caps
-- and the tracked XP bar, free of addon children. Only our panel follows
-- the validated anchor. Edit Mode owns the frames and their layout.
A.nativeBarHosts = setmetatable({}, {__mode="k"})
A.profileVisibilityChecks = {}
-- Most anchors are the actual painted surface. The stock chat border is
-- also a layout guide when Blizzard fades the whole background to zero.
A.profileAnchorChecks = {}
function A.profileAnchorVisible(key,parent,anchor,profile)
    if not A.edgeVisible(parent) then return false end
    local check=A.profileAnchorChecks[key]
    if check and targets[key]==builtins[key] then return check(parent,anchor,profile) end
    return A.edgeVisible(anchor)
end

local readable, available = A.readableProfileValue, A.availableWeatherRegion
local function name(value)
    return readable(value) and type(value) == "string" and value ~= ""
end
local function changed(key, membershipChanged)
    -- Registry replacements and XP ownership changes invalidate the old art.
    if A.weatherProfileChanged then A.weatherProfileChanged(key, membershipChanged, true) end
end

function A.hasWeatherProfile(key, layout)
    local layouts = profiles[key]
    if not layouts then return false end
    if not layout then return true end
    local profile = layouts[layout]
    return readable(profile) and profile ~= nil
end

function A.builtinWeatherTargetActive(key, layout)
    local db = A.profileSettings or SkycoatDB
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
local bar2Setting, bar3Setting = "PROXY_SHOW_ACTIONBAR_2", "PROXY_SHOW_ACTIONBAR_3"
local nativeXP
local watched = setmetatable({}, {__mode="kv"})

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
    -- EditModeActionBarMixin runs UpdateVisibility and repositions the
    -- whole stack during PLAYER_REGEN_DISABLED. On protected hosts use
    -- only the script notifications below, never install method wrappers
    -- (including the Show/Hide fallback when a script is unavailable).
    if (key=="xp" or A.actionBarNames and A.actionBarNames[key] or A.actionCaps and A.actionCaps[key]
        or A.actionUtilities and A.actionUtilities[key])
        and region.IsProtected then
        local protected=region:IsProtected()
        if not readable(protected) or protected then return end
    end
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
        -- Some script regions reject a frame-only script at the probe.
        -- A missing optional notification must not abort the whole binding.
        local ok,supported = true,region.HookScript
        if supported and region.HasScript then ok,supported=pcall(region.HasScript,region,script) end
        if ok and readable(supported) and supported then subscribe(key, region, script, callback, true)
        else A.watchWeatherMethods(key, region, methods, callback) end
    end
end

local function xpBarsChanged()
    if A.builtinWeatherTargetActive("actionbar")
        or profiles.xp and (not SkycoatDB or (SkycoatDB.enabled ~= false and SkycoatDB.xp ~= false)) then
        changed("xp")
    end
end

local observedSettings, pendingToggles = nil, {}
-- The stock ActionBars settings use a ten-second write cache while the server
-- mirrors GetActionBarToggles. A second click can arrive before the first ack.
local mirrorTimeout = 10
local function observeToggle(variable)
    Settings.SetOnValueChangedCallback(variable, function(_, _, value)
        if readable(value) and type(value) == "boolean" then
            local pending = {value=value, expires=GetTime()+mirrorTimeout}
            pendingToggles[variable] = pending
            if C_Timer and C_Timer.After then
                C_Timer.After(mirrorTimeout, function()
                    if pendingToggles[variable] ~= pending then return end
                    pendingToggles[variable] = nil
                    local ok, mirrored = pcall(Settings.GetValue, variable)
                    if not ok or not readable(mirrored) or mirrored ~= value then xpBarsChanged() end
                end)
            end
        else
            pendingToggles[variable] = nil
        end
        xpBarsChanged()
    end)
end
local function observeXPBars()
    if Settings and Settings.SetOnValueChangedCallback and observedSettings ~= Settings then
        pendingToggles = {}
        observeToggle(bar2Setting)
        observeToggle(bar3Setting)
        observedSettings = Settings
    end
    -- A row can hide without a settings change. XP owns its subscriptions
    -- even when the user has turned off weather on the action bars.
    A.watchWeatherRegion("xp", MultiBarBottomLeft, xpBarsChanged)
    A.watchWeatherRegion("xp", MultiBarBottomRight, xpBarsChanged)
end

local function settingToggle(variable)
    local ok,mirrored=pcall(Settings.GetValue,variable)
    if not ok then return end
    local pending = pendingToggles[variable]
    if not pending or not readable(mirrored) or type(mirrored) ~= "boolean" then return mirrored end
    if observedSettings == Settings and GetTime() < pending.expires then return pending.value end
    return mirrored
end

local function occupiesXP(bar, enabled, hasToggles)
    if hasToggles then
        if not readable(enabled) then return end
        -- A loading proxy can return nil while the stock row is already
        -- available. Do not infer a free half if both sources are missing.
        if enabled==nil then
            if not available(bar) then return end
        elseif type(enabled)~="boolean" then return
        elseif not enabled then return false end
    end
    if not readable(bar) then return end
    -- Before the native holder loads, only a known setting can reserve a half.
    if not bar then return hasToggles end
    -- IsShownOverride can report the external toggle even while Edit
    -- Mode hides the row. Only a visibly occupied half covers XP.
    if available(bar) then return bar:IsVisible() end
end

-- Forever's first two optional rows are Bar 2 (left) and Bar 3 (right).
-- The suffix selects the exposed half, opposite the visible row.
local function xpSpan()
    local bar2, bar3, hasToggles = nil, nil, true
    if Settings and Settings.GetValue then
        bar2, bar3 = settingToggle(bar2Setting), settingToggle(bar3Setting)
    elseif GetActionBarToggles then
        bar2, bar3 = GetActionBarToggles()
    else
        hasToggles = false
    end
    local left = occupiesXP(MultiBarBottomLeft, bar2, hasToggles)
    local right = occupiesXP(MultiBarBottomRight, bar3, hasToggles)
    if not readable(left) or type(left) ~= "boolean" or not readable(right) or type(right) ~= "boolean" then return end
    if left and right then return "COVERED" end
    if left then return "RIGHT" end
    if right then return "LEFT" end
    return "FULL"
end

function A.xpWeatherSpan()
    local ok, span = pcall(xpSpan)
    if ok then return span end
end

local function xpContainerFor(region)
    local container = watched[region]
    local nativeRim = A.builtinWeatherTargetActive("xp") and (A.hasWeatherProfile("xp", xpLayout)
        or A.hasWeatherProfile("xp", xpLayout.."-Left") or A.hasWeatherProfile("xp", xpLayout.."-Right"))
    if (nativeRim or A.builtinWeatherTargetActive("actionbar")) and container
        and (rawequal(container, MainStatusTrackingBarContainer) or rawequal(container, SecondaryStatusTrackingBarContainer)) then
        return container
    end
end
local function xpChanged(region)
    if xpContainerFor(region) then xpBarsChanged() end
end
local xpPlacement = {"SetParent", "SetScale", "SetPoint", "ClearAllPoints", "SetAllPoints"}
local xpArtwork = {"SetAtlas", "SetTexture", "SetColorTexture"}
local xpSwitch = {"ApplyPendingBarToShow"}
local xpOpacity = {"SetAlpha", "SetVertexColor"}
local paintedXP = setmetatable({}, {__mode="k"})
local function xpFaded(region)
    local container = xpContainerFor(region)
    if not container or not rawequal(region, container.BarFrameTexture) then return end
    local ok, painted = pcall(A.weatherRegionPainted, region)
    painted = ok and painted
    if paintedXP[region] ~= painted then
        paintedXP[region] = painted
        xpBarsChanged()
    end
end
local function observe(region, container, methods)
    if not available(region) or watched[region] then return end
    watched[region] = container
    A.watchWeatherRegion("xp", region, xpChanged)
    if methods then A.watchWeatherMethods("xp", region, methods, xpChanged) end
    return true
end
local function xpTrack(container)
    local index = StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum.Experience
    local bars = container.bars
    if A.finite(index) and readable(bars) and type(bars)=="table" then return bars[index],index end
end
local function observeXP(container)
    if not available(container) then return end
    observe(container, container, xpSwitch)
    local fade = container.FadeInAnimation
    if available(fade) and not watched[fade] and fade.HookScript then
        watched[fade] = container
        subscribe("xp", fade, "OnFinished", xpChanged, true)
    end
    observe(container.Selection, container)
    local art = container.BarFrameTexture
    if observe(art, container, xpPlacement) then
        A.watchWeatherMethods("xp", art, xpArtwork, xpChanged)
        A.watchWeatherMethods("xp", art, xpOpacity, xpFaded)
    end
    if available(art) then paintedXP[art] = A.weatherRegionPainted(art) end
    local track=xpTrack(container)
    observe(track, container, xpPlacement)
end

-- All three regions share the container's local units in the stock layout.
-- Pixel rounding in GetRect may introduce a small floating-point difference.
local function near(a, b)
    return A.finite(a) and A.finite(b) and math.abs(a-b) < .01
end

-- In the 17-unit frame the centered 13-unit atlas begins two units
-- below the top. Keep the original depth and clearance above xpTrack
-- while letting the renderer stretch only the width of the band.
local wideRims=setmetatable({}, {__mode="k"})
local function wideRim(profile)
    if wideRims[profile] then return wideRims[profile] end
    local fitted={layers={}}
    for k,v in pairs(profile) do if k~="layers" then fitted[k]=v end end
    fitted.height=17
    for i,layer in ipairs(profile.layers) do
        local row={}
        for k,v in pairs(layer) do row[k]=v end
        if layer.relativePoint=="TOPLEFT" then row.y=layer.y-2 end
        fitted.layers[i]=row
    end
    wideRims[profile]=fitted
    return fitted
end
local function visibleXP(container)
    if not A.edgeVisible(container) or not container.GetShownBar then return end
    local experience,index=xpTrack(container)
    local selection = container.Selection
    if not readable(selection) then return nil,"selection unavailable" end
    if selection then
        if not available(selection) then return nil,"selection unavailable" end
        local shown = selection:IsShown()
        if not readable(shown) or shown ~= false then return nil,"editing layout" end
    end
    local track, art = container:GetShownBar(), container.BarFrameTexture
    local atlas=A.edgeAtlas(art)
    if not A.edgeVisible(track) or not readable(experience) or track ~= experience
        or not readable(track.barIndex) or track.barIndex ~= index or not readable(track.isExpBar)
        or track.isExpBar ~= true then return nil,"no XP track" end
    if not A.edgeVisible(art) or not A.weatherRegionPainted(art) then return nil,"rim hidden" end
    if atlas~="ui-hud-experiencebar-frame" and atlas~="ui-hud-experiencebar-frame-c60" then
        return nil,"unsupported rim atlas"
    end
    local trackParent, artParent = track:GetParent(), art:GetParent()
    if not readable(trackParent) or not readable(artParent)
        or trackParent ~= container or artParent ~= container then return nil,"rim parent" end
    return track,art
end

-- Only the native main bar sits below XP. Both optional rows keep their
-- own weather. This can run in combat, so never measure or move a bar.
function A.xpCoversBar(key,parent)
    if key~="actionbar" or not rawequal(parent,MainActionBar) or not A.nativeBarHosts[parent]
        or not A.builtinWeatherTargetActive(key) then return false end
    local ok,track=pcall(visibleXP,MainStatusTrackingBarContainer)
    if ok and track then return true end
    ok,track=pcall(visibleXP,SecondaryStatusTrackingBarContainer)
    return ok and track~=nil
end

local function xpIn(container)
    observeXP(container)
    local track,art=visibleXP(container)
    if not track then return nil,art end

    -- InitializeBars() sizes and anchors this track inside the container.
    -- Forever can stretch the frame to the full 1192x17 container even
    -- though GetAtlasInfo reports the source tile (1020x13). Keep the
    -- centered original as well. Split the actual rendered width, not the tile.
    local x,y,w,h = container:GetRect()
    local tx,ty,tw,th = track:GetRect()
    local ax,ay,aw,ah = art:GetRect()
    local adjustment = STATUS_BAR_SIZE_ADJUSTMENT
    if not (A.finite(x) and A.finite(y) and A.finite(adjustment)
        and near(w, STATUS_BAR_CONTAINER_WIDTH) and near(h, STATUS_BAR_CONTAINER_HEIGHT)
        and near(tx, x+1) and near(ty, y+adjustment-1)
        and near(tw, w-adjustment) and near(th, h-adjustment)) then return nil,"track bounds" end
    if not (A.finite(aw) and A.finite(ah)
        and near(ax, x+(w-aw)/2) and near(ay, y+(h-ah)/2)) then return nil,"rim bounds" end
    local scale = container:GetEffectiveScale()
    if not near(track:GetEffectiveScale(), scale) or not near(art:GetEffectiveScale(), scale) then return nil,"rim scale" end
    if not (near(w,1192) and near(h,17) and near(aw,w) and near(ah,h)) then
        local info = C_Texture.GetAtlasInfo(xpLayout)
        if not readable(info) or not info or not near(aw, info.width) or not near(ah, info.height) then
            return nil,("rim %.1f x %.1f"):format(aw,ah)
        end
    end
    A.nativeBarHosts[track]=true
    return xpLayout, track, art, aw, ah
end

nativeXP = function()
    if not readable(FlareUI_XPBar) or FlareUI_XPBar then return end
    local main, secondary = MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer
    local ok, layout, parent, anchor, w, h = pcall(xpIn, main)
    if ok and layout then
        pcall(observeXP, secondary)
        return layout, parent, anchor, w, h
    end
    local other,track,art,width,height=xpIn(secondary)
    if other then return other,track,art,width,height end
    A.xpLayoutStatus=track or (ok and parent) or "container unavailable"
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

local function resolve(key, resolver, layouts, prepare)
    local layout, parent, anchor, w, h, span, blocked, fitted, dormant
    if prepare and key=="actionbar" and resolver==builtins[key] then
        -- Track native XP visibility even when both rows cover the rim
        -- or the XP weather module is disabled.
        pcall(observeXP,MainStatusTrackingBarContainer)
        pcall(observeXP,SecondaryStatusTrackingBarContainer)
    end
    if key == "xp" then
        A.xpLayoutStatus="bar settings unavailable"
        observeXPBars()
        span = xpSpan()
        if not span or span == "COVERED" then return end
        A.xpLayoutStatus=nil
    end
    local claimed = false
    if resolver == builtins[key] then
        if A.hasUnmappedWeatherAdapter and A.hasUnmappedWeatherAdapter(key, A.profileSkinAdapters) then return end
        if A.resolveSkinWeatherTarget then
            claimed, layout, parent, anchor, w, h = A.resolveSkinWeatherTarget(key, span)
            if not readable(claimed) then return end
        end
    end
    if not claimed then
        if resolver == nativeXP and not A.hasWeatherProfile(key, xpLayout .. xpSuffix[span]) then return end
        if resolver == builtins[key] then
            layout, parent, anchor, w, h, blocked, fitted, dormant = resolver(key, layouts, prepare)
        else layout, parent, anchor, w, h = resolver(key) end
    end
    if not name(layout) then return end
    if span then layout = layout .. xpSuffix[span] end
    local profile = layouts[layout] or fitted
    if not readable(profile) or not profile or not available(parent) or not parent.GetFrameLevel
        or not available(anchor) or not anchor.GetRect
        or not A.finite(w) or w <= 0 or not A.finite(h) or h <= 0 then return end
    if not (prepare and dormant) and not A.profileAnchorVisible(key,parent,anchor,profile) then return end
    if resolver==nativeXP and not claimed and near(w,1192) and near(h,17)
        and profile.height==13 and profile.layers then profile=wideRim(profile) end
    if span and span ~= "FULL" then return parent, anchor, profile, w / 2, h, layout, span end
    return parent, anchor, profile, w, h, layout, nil, blocked, dormant
end

function A.resolveWeatherProfile(key,prepare)
    if not name(key) or not profiles[key] or not targets[key] then return end
    local ok, parent, anchor, profile, w, h, layout, span, blocked, dormant =
        pcall(resolve, key, targets[key], profiles[key], prepare)
    if ok and parent then return parent, anchor, profile, w, h, layout, span, blocked, dormant end
end
