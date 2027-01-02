-- Session-only tracker for the geometry measured on the supported FlareUI releases.
-- Public callbacks signal changes. The private frame layout is version gated.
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
    function source.subscribe(notify,subscribe)
        changed,watch=notify,subscribe
        if pad then watch(pad,{"Opened","Closed","MarkItem","ShowHints"},notify) end
        local painted -- The first notification may restore an initially faded host.
        watch(tracker,{"SetFadeAlpha"},function(_,alpha)
            local visible=adapter.finite(alpha) and alpha>.002
            if visible~=painted then painted=visible; notify() end
        end)
        -- Ignore the pooled rows, including their text, IDs and secure buttons.
        api:RegisterCallback(source,notify)
        return function() api:UnregisterCallback(source) end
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
    if not tracker then return "FlareUI ObjectiveTracker missing. Restart WoW after updating FlareUI." end
    if not api then return "QuestTrackerAPI missing. Restart WoW after updating FlareUI." end
    if api.version~=1 then return "QuestTrackerAPI v"..tostring(api.version).." detected. Expected v1." end
    for _,key in ipairs({"IsActive","RegisterCallback","UnregisterCallback"}) do
        if type(api[key])~="function" then return "QuestTrackerAPI."..key.." missing." end
    end
    for _,key in ipairs({"GetFrame","WantedInMode"}) do
        if type(tracker[key])~="function" then return "ObjectiveTracker."..key.." missing." end
    end
    if not tracker.Pad or type(tracker.Pad.Parts)~="function" then return "ObjectiveTracker.Pad.Parts missing." end
end

local function state(source)
    local query=SkycoatWeatherProfiles.GetIntegrationState
    if query then return query("FlareUI") end
    -- Earlier builds expose retirement only through observer teardown.
    return source.retired and "FAILED" or "ACTIVE"
end

-- Report the last safe layout decision without inspecting frames on demand.
function adapter.status()
    local source=adapter.running
    if not source then return "FlareUI integration stopped. Use /scflare start." end
    local status,detail=state(source)
    if status=="WAITING" then return detail or "FlareUI integration is waiting for activation." end
    if status~="ACTIVE" then
        return "FlareUI integration failed. "..(detail or "See /skycoat doctor.").." Retry with /scflare start."
    end
    if source.problem then return "FlareUI "..source.version.." · Geometry unavailable for "..source.problem end
    return "FlareUI "..source.version.." · Integration active. "..(source.status or "Use /skycoat doctor to check individual surfaces.")
end

function adapter.toggle(start)
    if not start then
        if adapter.running then adapter.running=nil; adapter.install(nil) end
        return "FlareUI integration stopped."
    end
    local current=adapter.running
    if current then
        local status=state(current)
        if status=="WAITING" then return adapter.status() end
        if status=="ACTIVE" and current.host==FlareUI then
            if current.refresh then current.refresh() end
            return adapter.status()
        end
    end
    local version,reason=adapter.release()
    if not version then return reason end
    local host,api=FlareUI,FlareUI_QuestTrackerAPI
    local prefix="FlareUI "..version.." · "
    local missing=missingTracker(host,api)
    local other=host and (FlareUI_UnitFramesAPI or host.Minimap or host.OwnBars or host.XPBar or host.Chat)
    if missing and not other then return prefix..missing end
    local source=missing and {status=missing} or trackerSource(host,api)
    source.version,source.host=version,host
    adapter.running=nil
    local registered,err=adapter.install(source)
    if not registered then return prefix.."FlareUI integration could not register. "..(err or "") end
    adapter.running=source
    if state(source)~="ACTIVE" then return adapter.status() end
    if missing then return prefix.."Integration active. "..missing end
    local profile=host.db and host.db.profile
    if profile and profile.objectivetracker and profile.objectivetracker.enabled==false then
        return prefix.."Integration active. Quest Tracker is disabled."
    end
    return prefix.."FlareUI integration enabled until reload. Check /scflare status or use /scflare stop."
end
