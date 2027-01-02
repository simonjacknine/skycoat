-- Public callbacks signal changes. Verify private frame geometry before fitting.
local _,adapter=...
local function near(a,b) return math.abs(a-b)<.01 end
local function contact(stripTop)
    return {minWidth=180,maxWidth=500,left=8,right=8,top=3,height=27,stripTop=stripTop}
end
local contacts={flareui=contact(-4),blizzard=contact(-3.5),custom=contact()}

local function matches(region,root,x,y,w,h)
    local box=adapter.bounds(region)
    return box and box.scale==root.scale and near(box.x-root.x,x) and near(root.top-box.top,y)
        and near(box.width,w) and near(box.height,h)
end

local function stripMatches(head,root,spec)
    local strip=head.ftStrip
    if not spec.stripTop then
        return not strip or not (strip.L:IsShown() or strip.M:IsShown() or strip.R:IsShown())
    end
    -- The transparent ends overhang the widget. Only the middle stretches.
    return strip and matches(strip.L,root,-11,spec.stripTop,90,40)
        and matches(strip.M,root,79,spec.stripTop,root.width-152,40)
        and matches(strip.R,root,root.width-73,spec.stripTop,90,40)
end

-- FlareUI paints a second strip at the foot of the window. Modern
-- ("custom") only paints the selected border, with Thin at half size.
local function footDepth(db,head,header,root)
    if db.frameStyle=="flareui" then
        local strip=head.foot and head.foot.ftStrip
        local middle=strip and adapter.bounds(strip.M)
        if middle and middle.scale==header.scale then
            return header.top-middle.top+middle.height/2
        end
    elseif db.frameStyle=="custom" and db.borderTexture~="None" then
        local inset=db.borderTexture=="FlareUI Thick" and 3 or 1.5
        return header.top-root.top+root.height-inset
    end
end

-- Keep the top deposit clear of the title and buttons.
local function clearControls(head,header)
    local title=adapter.bounds(head.title)
    if not title or title.scale~=header.scale or title.top>header.top-2
        or title.x<header.x or title.x+title.width>header.x+header.width then return false end
    for _,key in ipairs({"minimize","zone","sort","autoAccept","autoTurnIn"}) do
        local button=head[key]
        if key=="minimize" or (button and button:IsShown()) then
            local b=adapter.bounds(button)
            if not b or b.scale~=header.scale or b.top>header.top-2 or b.x<title.x+title.width
                or b.x+b.width>header.x+header.width+.01 then return false end
        end
    end
    return true
end

local function trackerSource(host,api)
    local tracker,pad=host.ObjectiveTracker,host.PadTracker
    local source={contacts=contacts}
    local watched=setmetatable({},{__mode="k"})
    local changed,watch
    local function observe(region)
        if region and not watched[region] then
            watched[region]=true
            watch(region,"layout",changed)
            watch(region,{"SetPoint","ClearAllPoints","SetScale"},changed)
        end
    end
    function source.subscribe(notify,subscribe,cleanup)
        changed,watch=notify,subscribe
        if pad then watch(pad,{"Opened","Closed","MarkItem","ShowHints"},notify) end
        -- The v1 callback follows item-button placement. Creating the
        -- holder or repainting its border can precede that notification.
        watch(tracker,{"Init","ApplyLook"},notify)
        local painted -- The first notification may restore an initially faded host.
        watch(tracker,{"SetFadeAlpha"},function(_,alpha)
            local visible=adapter.finite(alpha) and alpha>.002
            if visible~=painted then painted=visible; notify() end
        end)
        -- Install teardown first in case the host saves a listener before
        -- raising an error. Ignore the callback's pooled quest rows.
        cleanup(function() api:UnregisterCallback(source) end)
        api:RegisterCallback(source,notify)
    end
    function source.read()
        if FlareUI~=host or FlareUI_QuestTrackerAPI~=api or host.ObjectiveTracker~=tracker then return end
        local db=host.db.profile.objectivetracker
        local holder=tracker:GetFrame()
        if db.enabled==false or not tracker.WantedInMode() then
            if not holder then return {owner="native"} end
            return
        end
        if not holder or holder~=FlareUI_ObjectiveTracker then
            return nil,"Waiting for the FlareUI tracker holder."
        end
        observe(holder)
        if pad and (pad.open or (pad.hints and pad.hints:IsVisible())) then
            return nil,"Gamepad controls active."
        end
        local parts=tracker.Pad.Parts()
        local state,head=parts.state,parts.header
        if parts.holder~=holder or state.never or state.preview or state.editMode then
            return nil,"Tracker hidden, in preview or in Edit Mode."
        end
        local spec=contacts[db.frameStyle]
        if not spec then return nil,"Unknown tracker style." end
        local mini=parts.miniButton
        if mini then observe(mini) end
        if not api:IsActive() then
            if db.minimizeStyle=="button" and mini and mini==FlareUI_ObjectiveTrackerButton
                and not holder:IsShown() and mini:GetParent()==UIParent and mini:IsVisible() then
                return {owner="flareui",state="plus",button=mini,clear=true}
            end
            return nil,"Tracker hidden. Track a quest and open the list."
        end
        local root,header=adapter.bounds(holder),adapter.bounds(head)
        local scroll=parts.scroll
        if not root or not header or scroll:GetParent()~=holder then return end
        local minimized=not scroll:IsShown()
        -- With the list closed FlareUI leaves a three-unit margin on both
        -- sides of the same 27-unit title. It hides the scroll child.
        if minimized then
            if not near(root.height,33) then return nil,"Unexpected minimized height." end
        elseif not matches(scroll,root,0,40,root.width,root.height-54) then
            return nil,"Unexpected list bounds."
        end
        if not stripMatches(head,root,spec) then return nil,"Unsupported header strip or border." end
        if not clearControls(head,header) then return nil,"Insufficient title or button clearance." end

        return {owner="flareui",style=db.frameStyle,state=minimized and "header" or "open",
            holder=holder,header=head,clear=true,foot=not minimized and footDepth(db,head,header,root)}
    end
    -- Screen edges clip off-screen air naturally. Test the actual distance
    -- to the optional companion column in the header's coordinate system.
    function source.clearBand(header,reach)
        local column=ForeverTrackerCompanion
        if not column then return true end
        observe(column)
        if not column:IsVisible() then return true end
        local b=adapter.bounds(column)
        if not b then return false end
        local k=b.scale/header.scale
        return b.top*k<=header.top-2 or (b.top-b.height)*k>=header.top+64
            or (b.x+b.width)*k<=header.x-reach or b.x*k>=header.x+header.width+reach
    end
    return source
end

local function missingTracker(host,api)
    local tracker=host and host.ObjectiveTracker
    if type(tracker)~="table" then return "FlareUI ObjectiveTracker missing. Restart WoW after updating FlareUI." end
    if type(api)~="table" then return "QuestTrackerAPI missing. Restart WoW after updating FlareUI." end
    if api.version~=1 then return "QuestTrackerAPI v"..tostring(api.version).." detected. Expected v1." end
    for _,key in ipairs({"IsActive","RegisterCallback","UnregisterCallback"}) do
        if type(api[key])~="function" then return "QuestTrackerAPI."..key.." missing." end
    end
    for _,key in ipairs({"GetFrame","WantedInMode"}) do
        if type(tracker[key])~="function" then return "ObjectiveTracker."..key.." missing." end
    end
    if type(tracker.Pad)~="table" or type(tracker.Pad.Parts)~="function" then return "ObjectiveTracker.Pad.Parts missing." end
end

-- A resolver and its observers capture the same module at registration.
-- Replacing one without changing the public APIs must also retire its hooks.
local modules={"ObjectiveTracker","PadTracker","UnitFrames","Minimap","OwnBars","ActionBars","DataBar","XPBar","Chat"}
local function unitAPI()
    local api=FlareUI_UnitFramesAPI
    if type(api)=="table" and api.version==1 and type(api.GetFrame)=="function"
        and type(api.GetPortrait)=="function" then return api end
end
local function current(source)
    if source.host~=FlareUI or source.unitAPI~=unitAPI()
        or source.trackerAPI~=FlareUI_QuestTrackerAPI then return false end
    for _,key in ipairs(modules) do
        if source.modules[key]~=FlareUI[key] then return false end
    end
    return (source.read~=nil)==(missingTracker(FlareUI,FlareUI_QuestTrackerAPI)==nil)
end

function adapter.liveSource()
    local host,api=FlareUI,FlareUI_QuestTrackerAPI
    if type(host)~="table" then return nil,"Waiting for FlareUI." end
    local version,reason=adapter.release()
    if not version then return nil,reason end
    local missing,units=missingTracker(host,api),unitAPI()
    if missing and not (FlareUI_ObjectiveTracker or units or host.Minimap or host.OwnBars
        or host.DataBar or host.XPBar or host.Chat) then
        return nil,"FlareUI "..version.." · "..missing
    end
    local source=missing and {status=missing} or trackerSource(host,api)
    source.version,source.host=version,host
    source.trackerAPI,source.unitAPI=api,units
    source.modules={}
    for _,key in ipairs(modules) do source.modules[key]=host[key] end
    return source
end

local function state(source)
    local query=SkycoatWeatherProfiles.GetIntegrationState
    if query then return query("FlareUI") end
    -- Earlier builds expose retirement only through observer teardown.
    if not source then return "WAITING" end
    return source.retired and "FAILED" or "ACTIVE"
end

-- Report the last safe layout decision without inspecting frames on demand.
function adapter.status()
    local source=adapter.running
    if adapter.reason then return adapter.reason end
    if adapter.failure then return "FlareUI integration failed. "..adapter.failure end
    local status,detail=state(source)
    if status=="STOPPED" or not adapter.unregister then return "FlareUI integration stopped until reload." end
    if status=="WAITING" then return detail or "FlareUI integration is waiting for activation." end
    if status~="ACTIVE" then
        return "FlareUI integration failed. "..(detail or "See /skycoat doctor.")
    end
    if source.problem then return "FlareUI "..source.version.." · Geometry unavailable for "..source.problem end
    return "FlareUI "..source.version.." · Integration active. "..(source.status or "Use /skycoat doctor to check individual surfaces.")
end

-- A host may publish an API after login. Keep healthy subscriptions intact
-- and retry incomplete detection or retired bindings on a safe world entry.
local retry=CreateFrame("Frame")
retry:RegisterEvent("PLAYER_ENTERING_WORLD")
retry:SetScript("OnEvent",function(self)
    if InCombatLockdown() then self:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    local source=adapter.running
    local status=state(source)
    if status=="ACTIVE" then
        if not source or not source.version then return end
        local ok,unchanged=pcall(current,source)
        if ok and unchanged then return end
    elseif status~="FAILED" and not adapter.reason then return end
    adapter.install()
end)

function adapter.stop()
    retry:UnregisterEvent("PLAYER_ENTERING_WORLD")
    retry:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if adapter.unregister then adapter.unregister() end
    adapter.unregister,adapter.running,adapter.reason,adapter.failure=nil,nil,nil,nil
    return adapter.status()
end

-- Register after every surface module, even when both dependencies are ready.
adapter.install()
