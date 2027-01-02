local packageName, adapter = ...
local function near(a,b) return math.abs(a-b)<.01 end

-- The probe and the integration both use private regions. Accept only releases
-- whose layout code has been replayed against the real measurement commands.
local releases={["7.4.11"]=true,["7.4.12"]=true}
function adapter.release()
    local interface=select(4,GetBuildInfo())
    if interface~=16001 then
        return nil,"WoW interface "..tostring(interface).." detected. This build requires Forever 16001."
    end
    local version=C_AddOns.GetAddOnMetadata("FlareUI","Version")
    if not version or version=="" then return nil,"FlareUI version unavailable. Check installation and restart WoW." end
    if not releases[version] then
        return nil,"Unsupported FlareUI "..version..". This build supports 7.4.11 and 7.4.12."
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
    if source.version and not (ctx.tools.actionGrid and ctx.tools.verticalStrips and ctx.tools.unitPlate and ctx.tools.chatVeil) then
        error("Install the matching Skycoat and Skycoat_Palettes test update.",0)
    end
    local rows,dirty,stops={}, {}, {}
    local session={host=FlareUI,tools=ctx.tools,recheck=ctx.invalidate}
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
    if source.read then session.add("tracker",trackerSurface(source,ctx.tools)) end
    -- A repeated start asks the normal layout queue to remeasure the
    -- current hosts, without installing another set of observers.
    source.refresh=function()
        for _,row in ipairs(rows) do session.recheck(row.id) end
    end
    local function stop()
        source.retired,source.refresh=true,nil
        for i=#stops,1,-1 do pcall(stops[i]); stops[i]=nil end
    end
    local function subscribe(watch)
        session.watch=watch
        if source.subscribe then
            session.cleanup(source.subscribe(function() session.invalidate("tracker") end,watch))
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
    adapter.unregister,adapter.failure=SkycoatWeatherProfiles.RegisterIntegration("FlareUI",{
        apiVersion=1,kind="hero",priority=1,requiresPalettes=true,package=packageName,addon="FlareUI",
        detect=function() return source~=nil end,
        resolveSurfaces=function(ctx) return surfaces(source,ctx) end,
        bindInvalidation=function(_,watch) return source.bind(watch) end,
    })
    return adapter.unregister,adapter.failure
end

-- The optional sibling stays dormant until explicitly enabled.
adapter.install(nil)
