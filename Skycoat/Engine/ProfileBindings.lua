local _, A = ...
local profiles, targets, builtins = {}, {}, {}
A.weatherTargets = targets
local automatic, overrides = {}, {}
local function noNative() end
local function autoResolver(key)
    return builtins[key] or automatic[key] and noNative or nil
end
function A.explicitWeatherTarget(key) return overrides[key] ~= nil end
-- Keep the entire native action-bar stack, including the independent caps
-- and the tracked XP bar, free of addon children. Only our panel follows
-- the validated anchor. Edit Mode owns the frames and their layout.
A.nativeBarHosts = setmetatable({}, {__mode="k"})
A.profileVisibilityChecks = {}
-- Most anchors are the actual painted surface. The stock chat border is
-- also a layout guide when Blizzard fades the whole background to zero.
A.profileAnchorChecks = {}
function A.profileAnchorVisible(key,parent,anchor,profile,surface)
    if not A.edgeVisible(parent) then return false end
    local check=A.profileAnchorChecks[key]
    if check and not surface and not overrides[key] then return check(parent,anchor,profile) end
    return A.edgeVisible(anchor)
end

local readable, available = A.readableProfileValue, A.availableWeatherRegion
-- A shown, transparent bar may return to full opacity without another
-- layout notification. Keep its verified panel ready across rebinds.
function A.transparentBar(bar)
    if not available(bar) then return false end
    local shown=bar:IsVisible()
    if not readable(shown) or not shown then return false end
    local alpha=(bar.GetEffectiveAlpha or bar.GetAlpha)(bar)
    return A.finite(alpha) and alpha<=.002
end

local function name(value)
    return readable(value) and type(value) == "string" and value ~= ""
end
local function changed(key, membershipChanged)
    -- Registry replacements and XP ownership changes invalidate the old art.
    if A.weatherProfileChanged then A.weatherProfileChanged(key, membershipChanged, true) end
end

function A.profileForLayout(key,layout)
    local layouts=profiles[key]
    return layouts and layouts[layout]
end

function A.hasWeatherProfile(key, layout)
    local layouts = profiles[key]
    if not layout and not overrides[key] and automatic[key] then return true end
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
    return builtins[key] ~= nil and not overrides[key] and A.hasWeatherProfile(key, layout)
end

function A.registerBuiltinWeatherTarget(key, resolver)
    assert(name(key) and type(resolver) == "function", "invalid built-in profile resolver")
    builtins[key] = resolver
    if not overrides[key] then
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
local xpGamepad = xpLayout.."-Gamepad"
local xpSuffix = {FULL="", LEFT="-Left", RIGHT="-Right"}
local bar2Setting, bar3Setting = "PROXY_SHOW_ACTIONBAR_2", "PROXY_SHOW_ACTIONBAR_3"
local nativeXP
local watched = setmetatable({}, {__mode="kv"})

-- Register observers once. A replaced layout can update its callback, since
-- native script and secure method hooks last until the next UI reload.
local subscriptions = setmetatable({}, {__mode="k"})
-- A secure hook retains its dispatch function. The registry must not keep
-- the region alive through a listener that closes over that same region.
local weakValues = {__mode="v"}
local first = {}
local function subscribe(key, region, event, callback, script, before)
    local events = subscriptions[region]
    if not events then events = setmetatable({},weakValues); subscriptions[region] = events end
    local owners = events[event]
    if not owners then
        owners = {}
        local function dispatch(...)
            -- Capture opaque texture assignments before validating the rim.
            local primary=owners[first]
            if primary and owners[primary] then pcall(owners[primary], ...) end
            for owner,listener in pairs(owners) do
                if owner~=first and owner~=primary then
                    local renderer=A.profileRenderer
                    local surface=type(owner)=="string" and renderer and renderer:boundSurface(owner)
                    if not surface or surface.owner.hero then pcall(listener, ...) end
                end
            end
        end
        local ok
        if script then ok = pcall(region.HookScript, region, event, dispatch)
        else ok = pcall(hooksecurefunc, region, event, dispatch) end
        if not ok then return end
        events[event] = owners
    end
    owners[key] = callback
    if before then owners[first] = key end
end

function A.clearWeatherWatchers(owner)
    for _, events in pairs(subscriptions) do
        for _, owners in pairs(events) do
            if owners[first]==owner then owners[first]=nil end
            owners[owner]=nil
        end
    end
end

function A.watchWeatherMethods(key, region, methods, callback, before)
    if not hooksecurefunc or not available(region) then return end
    -- EditModeActionBarMixin runs UpdateVisibility and repositions the
    -- whole stack during PLAYER_REGEN_DISABLED. On protected hosts use
    -- only the script notifications below, never install method wrappers
    -- (including the Show/Hide fallback when a script is unavailable).
    if (key=="xp" or A.actionBarNames and A.actionBarNames[key] or A.gamepadBars and A.gamepadBars[key]
        or A.actionCaps and A.actionCaps[key] or A.actionUtilities and A.actionUtilities[key])
        and region.IsProtected then
        local protected=region:IsProtected()
        if not readable(protected) or protected then return end
    end
    for _, method in ipairs(methods) do
        if type(region[method]) == "function" then subscribe(key, region, method, callback, false, before) end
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
local function xpSpan(gamepad)
    -- The gamepad track is independent of the two desktop rows, including
    -- the interval while Blizzard is hiding or restoring those rows.
    if gamepad then return "FULL" end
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
    local ok, span = pcall(xpSpan, targets.xp==nativeXP and A.gamepadInterface())
    if ok then return span end
end

local function xpContainerFor(region)
    local container = watched[region]
    local nativeRim = A.builtinWeatherTargetActive("xp") and (A.hasWeatherProfile("xp", xpLayout)
        or A.hasWeatherProfile("xp", xpGamepad)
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

local function xpIn(container,layout)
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
    -- Forever's GetExpectedWidth halves the actual container in gamepad
    -- mode. Its track retains the same three-unit inset and full height.
    local width=STATUS_BAR_CONTAINER_WIDTH
    if layout==xpGamepad then width=STATUS_BAR_CONTAINER_WIDTH_GAMEPAD end
    if not (A.finite(x) and A.finite(y) and A.finite(adjustment)
        and near(w, width) and near(h, STATUS_BAR_CONTAINER_HEIGHT)
        and near(tx, x+1) and near(ty, y+adjustment-1)
        and near(tw, w-adjustment) and near(th, h-adjustment)) then return nil,"track bounds" end
    if not (A.finite(aw) and A.finite(ah)
        and near(ax, x+(w-aw)/2) and near(ay, y+(h-ah)/2)) then return nil,"rim bounds" end
    local scale = container:GetEffectiveScale()
    if not near(track:GetEffectiveScale(), scale) or not near(art:GetEffectiveScale(), scale) then return nil,"rim scale" end
    if layout==xpGamepad then
        if not (near(w,596) and near(h,17) and near(aw,w) and near(ah,h)) then return nil,"gamepad rim bounds" end
    elseif not (near(w,1192) and near(h,17) and near(aw,w) and near(ah,h)) then
        local info = C_Texture.GetAtlasInfo(xpLayout)
        if not readable(info) or not info or not near(aw, info.width) or not near(ah, info.height) then
            return nil,("rim %.1f x %.1f"):format(aw,ah)
        end
    end
    A.nativeBarHosts[track]=true
    return layout, track, art, aw, ah
end

nativeXP = function(base)
    local main, secondary = MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer
    local ok, layout, parent, anchor, w, h = pcall(xpIn, main,base)
    if ok and layout then
        pcall(observeXP, secondary)
        return layout, parent, anchor, w, h
    end
    local other,track,art,width,height=xpIn(secondary,base)
    if other then return other,track,art,width,height end
    A.xpLayoutStatus=track or (ok and parent) or "container unavailable"
end
A.registerBuiltinWeatherTarget("xp", nativeXP)

-- A layout change in combat can only retire the previous width.
function A.profileVisibilityChecks.xp(_,_,layout)
    return A.gamepadInterface()==(layout==xpGamepad)
end

-- Providers return layout, parent frame, anchor region, width and height in
-- the parent's units. XP providers describe the full rim for every bar state.
-- Signal A.weatherProfileChanged(key) on local layout changes. Passing nil
-- releases the adapter and restores any native resolver.
function A.registerWeatherTarget(key, resolver)
    if not name(key) or not readable(resolver) or (resolver ~= nil and type(resolver) ~= "function") then return end
    if overrides[key] == resolver then return end
    overrides[key] = resolver
    resolver = resolver or autoResolver(key)
    local membershipChanged = (targets[key] == nil) ~= (resolver == nil)
    targets[key] = resolver
    changed(key, membershipChanged)
end

-- Keep the existing dirty queue and its layout budget for addon-only keys too.
function A.integrationRoutesChanged(key, present, notify, retire)
    automatic[key] = present or nil
    if overrides[key] then return end
    local previous = targets[key]
    targets[key] = autoResolver(key)
    if notify and A.weatherProfileChanged then
        A.weatherProfileChanged(key, (previous == nil) ~= (targets[key] == nil), retire)
    end
end

local function collectEffects(key,classes)
    if A.profileRenderer:preparedEffects(key,classes) then return end
    local handled,caps
    if automatic[key] and not overrides[key] then
        handled,caps=A.integrationEffects(key,classes)
        if handled then return end
    end
    if profiles[key] then
        local nativeBar=A.actionBarNames[key] and not automatic[key] and not overrides[key]
        for _,profile in pairs(profiles[key]) do
            A.collectProfileEffects(classes,profile,caps)
            if nativeBar then A.collectButtonFaceEffects(classes,profile) end
        end
    end
end

-- Build only when the Frames page asks. Keep individual IDs even when
-- multiple surfaces share a master switch, and include late adapter IDs.
function A.surfaceEffectOptions()
    local options,listed={},{}
    local function add(key,label)
        if not targets[key] then return end
        listed[key]=true
        local classes={}
        if pcall(collectEffects,key,classes) and next(classes) then
            options[#options+1]={key=key,label=label or A.moduleNames[key],classes=classes}
        end
    end
    add("player")
    add("target")
    add("actionbar","Action Bar 1 (Main)")
    for i=2,8 do add("actionbar"..i,"Action Bar "..i) end
    add("actioncapleft","Left End Cap")
    add("actioncapright","Right End Cap")
    add("actionmenu","Micro Menu")
    add("actionbags","Bag Bar")
    for _,key in ipairs(A.gamepadBarKeys) do add(key,"Gamepad · "..A.gamepadBars[key]) end
    add("xp")
    add("minimap")
    add("minimapHeader","Minimap Zone Header")
    add("minimapTracking","Minimap Tracking")
    add("minimapCalendar","Minimap Calendar")
    add("minimapAddons","Minimap AddOns")
    add("tracker")
    for i,key in ipairs(A.chatWindowKeys) do add(key,"Chat Window "..i) end
    local extra={}
    for key in pairs(targets) do
        if not listed[key] then extra[#extra+1]=key end
    end
    table.sort(extra)
    for _,key in ipairs(extra) do add(key,key:gsub("|","||"):gsub("%c"," ")) end
    return options
end

-- The native optional bars leave holes in the XP rim. Reserve the actual
-- columns at bind time. Their occupants can change later during lockdown.
local function xpColumns(bar,key,anchor,width,half)
    if not available(bar) or not readable(bar.actionButtons) or type(bar.actionButtons)~="table" then return end
    local count,lines,padding,row=bar.numButtonsShowable,bar.numRows,bar.buttonPadding,bar.isHorizontal
    local function valid(n,a,b) return A.finite(n) and n==math.floor(n) and n>=a and n<=b end
    if not valid(count,6,12) or not valid(lines,1,4) or not valid(padding,2,10)
        or not readable(row) or type(row)~="boolean" then return end
    local stride=math.ceil(count/lines)
    local columns=row and stride or math.ceil(count/stride)
    local x,y=anchor:GetRect()
    local box=A.edgeBox(bar,anchor,0,x,y,anchor:GetEffectiveScale())
    if not box or box.right<=box.left then return end
    local scale=(box.right-box.left)/(columns*(45+padding)-padding)
    if scale<.4999 or scale>2.0001 then return end
    local pitch=(45+padding)*scale
    local start=box.left-padding*scale/2
    local edge=(half-1)*width/2
    if box.right<=edge or box.left>=edge+width/2 or box.bottom>48 or box.top<0 then return true end
    local source={host=bar,key=key,count=count,pitch=pitch,start=start,columns=columns,
        margin=start-edge>pitch/2 or edge+width/2-(start+columns*pitch)>pitch/2,
        all=2^columns-1,flags={}}
    for i=0,count-1 do source.flags[i+1]=2^(row and i%stride or math.floor(i/stride)) end
    return source
end

-- Keep the two authored half-width movies intact. Pair matching snow
-- variants so both sides use the same material clock and motif.
local function pairXP(left,right,a,b)
    local function combine(l,r,outer)
        if not l or not r or #l~=#r then return end
        local layers={}
        for i,source in ipairs(l) do
            if source.class~=r[i].class then return end
            for index=1,2 do
                local layer={}
                for k,v in pairs(index==1 and source or r[i]) do layer[k]=v end
                layer.xpHalf=index
                if index==2 then
                    layer.x=layer.x+left.width
                    if layer.snowCover then layer.extendCover=true end
                end
                layers[#layers+1]=layer
                -- With alternating occupied columns the XP rim can show
                -- one more exposed run than the row above (two outer gaps).
                local slots=a
                if index==2 then slots=b end
                if outer and type(slots)=="table" and A.slotSurface(layer) then
                    layer.xpRun=1
                    for n=2,math.ceil(slots.columns/2)+1 do
                        local extra={}
                        for k,v in pairs(layer) do extra[k]=v end
                        extra.xpRun,extra.extendCover=n,layer.snowCover
                        layers[#layers+1]=extra
                    end
                end
            end
        end
        return layers
    end
    local layers=combine(left.layers,right.layers,true)
    if not layers then return end
    return {width=left.width+right.width,height=left.height,layers=layers,immersive=combine(left.immersive,right.immersive),
        left=left,right=right,xpSlots={a,b},snowCoverSalt=left.snowCoverSalt}
end

-- Both inputs are isolated, fitted copies. The native XP resolver keeps
-- its own cache and continues reading Blizzard slots during combat.
function A.maskedXP(left,right,lbits,rbits)
    local function half(bits,start)
        if bits==4095 then return true end
        if bits==0 then return false end
        return {start=start,columns=12,pitch=left.width/12,all=4095,measured=bits}
    end
    return pairXP(left,right,half(lbits,0),half(rbits,left.width))
end

local xpPair
local function xpSlotProfile(layouts,span,anchor,width)
    local left,right=layouts[xpLayout.."-Left"],layouts[xpLayout.."-Right"]
    if not left or not right or not left.layers or not right.layers or left.width~=510 or right.width~=510 then return end
    local a=span=="LEFT" or xpColumns(MultiBarBottomLeft,"actionbar2",anchor,width,1)
    local b=span=="RIGHT" or xpColumns(MultiBarBottomRight,"actionbar3",anchor,width,2)
    if type(a)~="table" and type(b)~="table" and not (a and b) then return end
    local function same(old,new)
        return old==new or type(old)=="table" and type(new)=="table" and old.host==new.host
            and old.count==new.count and old.pitch==new.pitch and old.start==new.start and old.columns==new.columns
            and old.margin==new.margin and old.flags[2]==new.flags[2]
    end
    if xpPair and xpPair.left==left and xpPair.right==right and same(xpPair.xpSlots[1],a)
        and same(xpPair.xpSlots[2],b) then return xpPair end
    xpPair=pairXP(left,right,a,b)
    return xpPair
end

local function resolve(key, resolver, layouts, prepare, ordered)
    local layout, parent, anchor, w, h, span, blocked, fitted, dormant, alternate
    if prepare and key=="actionbar" and resolver==builtins[key] then
        -- Track native XP visibility even when both rows cover the rim
        -- or the XP weather module is disabled.
        pcall(observeXP,MainStatusTrackingBarContainer)
        pcall(observeXP,SecondaryStatusTrackingBarContainer)
    end
    local base=xpLayout
    if key == "xp" then
        A.xpLayoutStatus="bar settings unavailable"
        local gamepad=resolver==nativeXP and A.gamepadInterface()
        if gamepad==nil then return end
        if gamepad then base=xpGamepad else observeXPBars() end
        span = xpSpan(gamepad)
        if not span or span=="COVERED" and resolver~=nativeXP then return end
        A.xpLayoutStatus=nil
    end
    if resolver==nativeXP then
        if span~="COVERED" and not A.hasWeatherProfile(key,base..xpSuffix[span]) then return end
        layout,parent,anchor,w,h=nativeXP(base)
    elseif resolver == builtins[key] then
        layout, parent, anchor, w, h, blocked, fitted, dormant, alternate = resolver(key, layouts, prepare, ordered)
    else
        layout, parent, anchor, w, h = resolver(key)
    end
    if not name(layout) then return end
    if resolver==nativeXP and span~="FULL" and A.prepareXPWeather then
        fitted=xpSlotProfile(layouts,span,anchor,w)
        if fitted then span="FULL" end
    end
    if span=="COVERED" then return end
    if span then layout = layout .. xpSuffix[span] end
    local profile = layouts[layout] or fitted
    if resolver==nativeXP and fitted then profile=fitted end
    if not readable(profile) or not profile or not available(parent) or not parent.GetFrameLevel
        or not available(anchor) or not anchor.GetRect
        or not A.finite(w) or w <= 0 or not A.finite(h) or h <= 0 then return end
    if not (prepare and dormant) and not A.profileAnchorVisible(key,parent,anchor,profile) then return end
    if resolver==nativeXP and (near(w,1192) or layout==xpGamepad) and near(h,17)
        and profile.height==13 and profile.layers then profile=wideRim(profile) end
    if span and span ~= "FULL" then return parent, anchor, profile, w / 2, h, layout, span end
    return parent, anchor, profile, w, h, layout, nil, blocked, dormant, alternate
end

function A.resolveWeatherProfile(key,prepare,ordered)
    if not name(key) or not targets[key] then return end
    if automatic[key] and not overrides[key] then
        local parent, anchor, profile, w, h, layout, span, blocked, dormant, alternate, surface =
            A.resolveIntegration(key, prepare, ordered)
        if parent == false then return end
        if parent then return parent, anchor, profile, w, h, layout, span, blocked, dormant, alternate, surface end
    end
    if not profiles[key] or not targets[key] or targets[key] == noNative then return end
    local ok, parent, anchor, profile, w, h, layout, span, blocked, dormant, alternate =
        pcall(resolve, key, targets[key], profiles[key], prepare, ordered)
    if ok and parent then return parent, anchor, profile, w, h, layout, span, blocked, dormant, alternate end
end
