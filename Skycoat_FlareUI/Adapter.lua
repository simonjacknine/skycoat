local packageName, adapter = ...
local function near(a,b) return math.abs(a-b)<.01 end

-- Gate both playback and capture on a minimum version. Each surface still
-- checks the APIs and geometry it uses. Keep capture labels safe for JSON.
local minimum={7,4,11}
local function supported(version)
    local parts={version:match("^[vV]?([0-9]+)%.([0-9]+)%.([0-9]+)(.*)$")}
    local suffix=parts[4]
    if not suffix or (suffix~="" and not suffix:match("^[+-][0-9A-Za-z][0-9A-Za-z._-]*$")) then return false end
    for i=1,3 do
        local n=tonumber(parts[i])
        if n~=minimum[i] then return n>minimum[i] end
    end
    -- A prerelease of the minimum predates the supported release.
    return suffix:sub(1,1)~="-"
end
function adapter.release()
    local interface=select(4,GetBuildInfo())
    if interface~=16001 then
        return nil,"WoW interface "..tostring(interface).." detected. This build requires Forever 16001."
    end
    local version=C_AddOns.GetAddOnMetadata("FlareUI","Version")
    if type(version)~="string" or version=="" then return nil,"FlareUI version unavailable. Check installation and restart WoW." end
    if not supported(version) then
        return nil,"Skycoat requires FlareUI "..table.concat(minimum,".").." or later."
    end
    return version
end

-- This is Skycoat's internal input, not a FlareUI API. Only a verified
-- source may confirm native delegation or an unobstructed weather envelope.
local function selectHeader(source)
    local layout,reason=source.read()
    if not layout then return false,nil,reason end
    if layout.owner=="native" then return nil end
    if layout.owner~="flareui" or layout.clear~=true then return false end
    if layout.state=="plus" then
        local button=adapter.bounds(layout.button)
        if not button or not near(button.width,18) or not near(button.height,18) then return false end
        if not source.clearBand(button,2) then return false,nil,"No clearance beside the companion column." end
        return layout.button,button,"plus"
    end
    if layout.state~="open" and layout.state~="header" then return false end
    local contact=source.contacts[layout.style]
    if not contact then return false end
    local holder,header=adapter.bounds(layout.holder),adapter.bounds(layout.header)
    if not holder or not header or layout.header:GetParent()~=layout.holder
        or holder.scale~=header.scale or holder.width<contact.minWidth or holder.width>contact.maxWidth
        or not near(header.height,contact.height) or not near(header.x-holder.x,contact.left)
        or not near(holder.x+holder.width-header.x-header.width,contact.right)
        or not near(holder.top-header.top,contact.top)
        or header.height+contact.top>holder.height then return false end

    -- Cover the full width of the moving native air layers.
    local reach=header.width*.10
    if source.clearBand then
        if source.clearBand(header,reach)~=true then
            return false,nil,"No clearance beside the companion column."
        end
    elseif not adapter.finite(layout.leftSpace) or not adapter.finite(layout.rightSpace)
        or layout.leftSpace<reach or layout.rightSpace<reach then return false end
    local foot=layout.foot
    if layout.state~="open" or not adapter.finite(foot) or foot<=header.height
        or math.abs(holder.height-contact.top-foot)>4 then foot=nil end
    return layout.header,header,layout.state,foot
end

local function trackerSurface(source,tools)
    local header=adapter.rails(tools.rails,269,27,0,0,269,27,.98)
    local plus=adapter.rails(tools.rails,18,18,0,0,18,18,.44)
    -- Keep the title and its weather at native depth. Only repeat the
    -- frozen lower rail on the window border, six units past each end of
    -- the title, leaving the scroll area free of extra weather.
    local framed=adapter.memo(function(w,foot)
        local p=adapter.rails(tools.rails,w,27,0,0,w,27,.98)
        for i=1,#p.layers do
            local row=p.layers[i]
            if row.y < -20 and (row.class=="ice" or row.class=="icefringe") then
                p.layers[#p.layers+1]=adapter.place(row,-6,row.y+27-foot,(w+12)/row.width,1)
            end
        end
        adapter.addTip(p,tools,w/3,foot)
        return p
    end)
    return function()
        local region,box,state,foot=selectHeader(source)
        if region==nil then source.status="Using the Blizzard tracker." return end
        if not region then source.status=state or "Unsupported header layout." return false end
        local compact=state=="plus"
        source.status=compact and "Plus button accepted." or "FlareUI header accepted."
        return compact and "FlareUI-Plus" or "FlareUI-Tracker",
            region,region,box.width,box.height,nil,compact and plus or foot and framed(box.width,foot) or header
    end
end

-- One owner for all host surfaces. A rejected or temporarily unreadable
-- replacement must never reveal the parked Blizzard artwork underneath.
adapter.modules={}
local function surfaces(source,ctx)
    if source.version and not (ctx.tools.actionGrid and ctx.tools.verticalStrips and ctx.tools.unitPlate
        and ctx.tools.chatVeil and ctx.tools.targetRain and ctx.tools.unitSnowfall and ctx.tools.buttonWeather
        and ctx.tools.unitSnow and ctx.tools.supportsSourceUV) then
        error("Install matching versions of Skycoat, Skycoat_Palettes and Skycoat_FlareUI.",0)
    end
    local rows,dirty,stops={}, {}, {}
    local session={host=source.host,unitAPI=source.unitAPI,tools=ctx.tools,recheck=ctx.invalidate}
    function session.invalidate(key)
        if InCombatLockdown() then dirty[key]=true end
        ctx.invalidate(key)
    end
    local seen=setmetatable({},{__mode="k"})
    function session.observe(key,region,methods,visibilityOnly)
        if not region then return end
        local keys=seen[region]
        if not keys then keys={}; seen[region]=keys end
        if keys[key] then return end
        keys[key]=true
        local function changed()
            if visibilityOnly then session.recheck(key) else session.invalidate(key) end
        end
        session.watch(region,"layout",changed)
        if methods then session.watch(region,methods,changed) end
    end
    local opacity=setmetatable({},{__mode="k"})
    function session.fade(key,region)
        if not region or opacity[region] then return end
        local state={}
        opacity[region]=state
        -- The panel inherits intermediate alpha. Recheck a previously
        -- transparent region only on crossing the visibility threshold.
        session.watch(region,{"SetAlpha"},function(_,alpha)
            if not adapter.finite(alpha) then return end
            local shown=alpha>.002
            if state.shown~=shown then
                state.shown=shown
                session.recheck(key)
            end
        end)
    end
    function session.add(key,resolve,visible)
        rows[#rows+1]={id=key,visible=function(...)
                if dirty[key] then return false end
                if not visible then return true end
                local ok,match=pcall(visible,...)
                return ok and match
            end,
            resolve=function(id,lookup)
                dirty[key]=nil
                if source.version and session.host~=FlareUI then return false end
                local ok,name,parent,anchor,w,h,blocked,profile,dormant=pcall(resolve,id,lookup)
                if not ok then
                    source.problem=key
                    if key=="tracker" then source.status="Tracker geometry unavailable." end
                    return false
                end
                if source.problem==key then source.problem=nil end
                return name,parent,anchor,w,h,blocked,profile,dormant
            end}
    end
    function session.cleanup(fn) if fn then stops[#stops+1]=fn end end
    if source.read then
        session.add("tracker",trackerSurface(source,ctx.tools))
    elseif source.version then
        -- A created tracker parks Blizzard's frame. Losing its public API
        -- does not return ownership to Blizzard.
        session.add("tracker",function() if FlareUI_ObjectiveTracker then return false end end)
    end
    local function stop()
        source.retired=true
        for i=#stops,1,-1 do pcall(stops[i]); stops[i]=nil end
    end
    local function subscribe(watch)
        session.watch=watch
        if source.subscribe then
            session.cleanup(source.subscribe(function() session.invalidate("tracker") end,watch,session.cleanup))
        end
        for _,init in ipairs(session.subscriptions) do init() end
    end
    source.bind=function(watch)
        local ok,err=pcall(subscribe,watch)
        if not ok then stop(); error(err) end
        return stop
    end
    session.subscriptions={}
    if source.version then
        for _,module in ipairs(adapter.modules) do
            local init=module(session)
            if init then table.insert(session.subscriptions,init) end
        end
    end
    return rows
end

function adapter.install(source)
    if adapter.unregister then adapter.unregister() end
    adapter.running,adapter.reason=nil,nil
    adapter.unregister,adapter.failure=SkycoatWeatherProfiles.RegisterIntegration("FlareUI",{
        apiVersion=1,kind="hero",priority=1,requiresPalettes=true,package=packageName,addon="FlareUI",
        -- Skycoat calls detect only after the host and shared palettes are
        -- loaded and combat has ended. Login can retry an early rejection.
        detect=function()
            if not source then source,adapter.reason=adapter.liveSource() end
            adapter.running=source
            return source~=nil
        end,
        resolveSurfaces=function(ctx) return surfaces(source,ctx) end,
        bindInvalidation=function(_,watch) return source.bind(watch) end,
    })
    return adapter.unregister,adapter.failure
end
