-- Integrations declare ownership once. Only the existing layout queue may
-- resolve frames. No adapter work is scheduled on the weather clock.
local _, A = ...
local readable, available = A.readableProfileValue, A.availableWeatherRegion
local registry, routes, commands, deferred = {}, {}, {}, {}
local failures, failurePackages, idle = {}, {}, {}
local paletteProvider,genericProvider
local function name(value)
    return readable(value) and type(value)=="string" and value~=""
end
local function locked()
    return A.runtime and A.runtime.combat or InCombatLockdown and InCombatLockdown()
end
local function preferred(a,b)
    if a.owner.priority~=b.owner.priority then return a.owner.priority>b.owner.priority end
    return a.owner.id<b.owner.id
end

local function currentSurface(key)
    return A.profileRenderer and A.profileRenderer:boundSurface(key)
end
-- Publish a replacement list so a failing resolver can remove itself while
-- its caller continues through the old list to a healthy candidate.
local function publish(owner,adding,resolving)
    for key,surface in pairs(owner.surfaces) do
        local list={}
        for _,entry in ipairs(routes[key] or {}) do
            if entry.owner~=owner then list[#list+1]=entry end
        end
        if adding then list[#list+1]=surface; table.sort(list,preferred) end
        routes[key]=list[1] and list or nil
        local current=currentSurface(key)
        local owns=current and current.owner==owner
        local notify=key~=resolving and (not current or owns or adding and preferred(surface,current))
        if notify or not routes[key] then idle[key]=nil end
        A.integrationRoutesChanged(key,routes[key]~=nil,notify,owns and not adding)
    end
end

local function record(id,stage,reason,package)
    failurePackages[id]=package
    local text=name(reason) and reason:sub(1,180) or "callback failed"
    failures[id]=stage.." · "..text
end
local function finish(owner)
    deferred[owner]=nil
    if owner.teardown then
        local teardown=owner.teardown
        owner.teardown=nil
        local ok,err=pcall(teardown)
        if not ok then record(owner.id,"teardown",err,owner.package) end
    end
    owner.surfaces,owner.spec,owner.palettes=nil,nil,nil
end
local function retire(owner,stage,reason,resolving)
    if owner.retired then return end
    owner.retired=true
    if stage then record(owner.id,stage,reason,owner.package) end
    registry[owner.id]=nil
    if owner.command then commands[owner.command]=nil end
    if owner.cancel then owner.cancel(); owner.cancel=nil end
    if owner.watching then A.clearWeatherWatchers(owner) end
    if owner.active then
        owner.active=false
        publish(owner,false,resolving)
    end
    if locked() then deferred[owner]=finish else finish(owner) end
end

local function watch(owner,object,methods,callback,before)
    assert(type(callback)=="function" and (methods=="layout" or type(methods)=="table"),"invalid observer")
    if owner.retired or locked() or not available(object) then return end
    if object.IsProtected then
        local protected=object:IsProtected()
        if not readable(protected) or protected then return end
    end
    owner.watching=true
    local function notify(...)
        if not owner.active then return end
        local ok,err=pcall(callback,...)
        if not ok then retire(owner,"observer",err) end
    end
    if methods=="layout" then A.watchWeatherRegion(owner,object,notify)
    else A.watchWeatherMethods(owner,object,methods,notify,owner.hero and before) end
end

-- The first combat notification checks the prepared panel immediately.
-- A burst can finish with different visibility. Recheck that panel once
-- on the driver, without binding it or retaining a retired adapter.
local weakKeys={__mode="k"}
local pending,checking=setmetatable({},weakKeys),setmetatable({},weakKeys)
local function checkVisibility()
    A.pendingIntegrationChecks=nil
    -- A visibility callback can notify another surface. Keep those
    -- notifications out of the table currently being traversed.
    pending,checking=checking,pending
    for surface,at in pairs(checking) do
        local key=surface.id
        if locked() and surface.owner.active and surface.checkedAt==at
            and currentSurface(key)==surface and not A.explicitWeatherTarget(key) then
            A.profileRenderer:checkVisibility(key,true)
        end
        checking[surface]=nil
    end
end

local function context(owner)
    -- Foreign regions never receive addon fields. Values must not hold
    -- their own keys alive in the client's Lua 5.1 collector.
    local frames=setmetatable({},{__mode="k"})
    local function invalidate(key)
        if not owner.active or not name(key) or not owner.surfaces[key]
            or A.explicitWeatherTarget(key) then return end
        local surface=owner.surfaces[key]
        local current=currentSurface(key)
        if current and preferred(current,surface) then return end
        -- During lockdown the ordinary queue also checks visibility. Coalesce
        -- the public notification burst without delaying native show/hide.
        if locked() then
            if checking[surface] then return end
            local now=GetTime()
            if surface.checkedAt==now then
                -- Generic resize invalidations already suspend the panel.
                if current==surface and not surface.rig then
                    pending[surface]=now
                    if not A.pendingIntegrationChecks then
                        A.pendingIntegrationChecks=checkVisibility
                        A.wakeProfileDriver()
                    end
                end
                return
            end
            surface.checkedAt=now
        end
        if A.invalidateAdapter then A.invalidateAdapter(key) end
    end
    return {apiVersion=1,id=owner.id,frames=frames,invalidate=invalidate}
end

local function capabilities(defaults,overrides)
    if not defaults and not overrides then return end
    local caps={}
    local function apply(values)
        if values==nil then return end
        assert(type(values)=="table","invalid capabilities")
        for key,value in pairs(values) do
            if key=="densityScale" then
                assert(A.finite(value) and value>=0 and value<=1,"invalid densityScale")
            else
                assert(type(value)=="boolean","invalid capability")
            end
            caps[key]=value
        end
    end
    apply(defaults)
    apply(overrides)
    return caps
end
local function insets(values)
    if not values then return end
    local result={}
    for _,side in ipairs({"top","left","right","bottom"}) do
        local n=values[side] or 0
        assert(A.finite(n),"invalid anchor inset")
        result[side]=n
    end
    return result
end
-- Give each adapter its own writable data. Preserve repeated references
-- (including staged flight tables) and only copy a layout on its first fit.
local function snapshot(source,seen)
    if type(source)~="table" then return source end
    seen=seen or {}
    if seen[source] then return seen[source] end
    local copy={}
    seen[source]=copy
    for key,value in pairs(source) do copy[snapshot(key,seen)]=snapshot(value,seen) end
    return copy
end
local function layoutLookup(key,rig)
    local cache=setmetatable({},{__mode="k"})
    return function(layout,width,height)
        local source,salt
        if rig then source=A.selectGenericProfile(rig,width,height)
        else
            source=A.profileForLayout(key,layout)
            if not source then source,salt=A.integrationBarTemplate(key,layout) end
        end
        if not source then return end
        local profile=cache[source]
        if not profile then
            profile=snapshot(source)
            if salt then profile.snowCoverSalt=salt end
            cache[source]=profile
        end
        return profile
    end
end
-- Settings and ownership share one canonical surface ID. A role is an
-- optional consistency check, never a second route around that switch.
local roles={unit_player="player",unit_target="target"}
local function declare(owner,rows)
    assert(type(rows)=="table" and #rows>0,"expected a surface list")
    local surfaces={}
    for _,row in ipairs(rows) do
        local key=row.id
        assert(name(key) and not surfaces[key],"invalid or duplicate surface")
        assert(row.role==nil or roles[row.role]==key,"unsupported or mismatched surface role")
        local resolve=owner.hero and row.resolve or nil
        assert(type(resolve)=="function" or type(row.getFrame)=="function" and name(row.preset),
            "expected getFrame and preset")
        assert(row.visible==nil or type(row.visible)=="function","invalid visibility check")
        local rig
        if owner.generic then
            rig=assert(genericProvider and genericProvider(row.preset),"unknown generic preset")
        end
        surfaces[key]={owner=owner,id=key,preset=row.preset,rig=rig,getFrame=row.getFrame,resolve=resolve,
            lookup=layoutLookup(key,rig),
            visible=row.visible,anchors=insets(row.anchors),
            capabilities=capabilities(owner.spec.capabilities,row.capabilities)}
    end
    owner.surfaces=surfaces
end
local function initialize(owner)
    local spec=owner.spec
    local ctx=context(owner)
    owner.stage="detect"
    if spec.detect then
        local detected=spec.detect(ctx)
        if owner.retired then return end
        if not readable(detected) or not detected then owner.waiting=true; return end
    end
    owner.stage="palettes"
    if spec.requiresPalettes and not owner.generic then
        ctx.tools=paletteProvider(snapshot)
        ctx.tools.supportsSourceUV=A.supportsSourceUV
        ctx.tools.actionContact=A.actionContact
        ctx.tools.actionShadow=A.actionShadow
        ctx.tools.actionExposure=A.actionExposure
        ctx.tools.xpExposure=A.xpExposure
        ctx.tools.maskedXP=A.maskedXP
        ctx.tools.actionGrid=function(key,spec) return A.measuredActionGrid(snapshot,key,spec) end
    end
    if spec.palettes then
        local palettes=spec.palettes(ctx)
        if owner.retired then return end
        assert(readable(palettes) and type(palettes)=="table","expected a preset map")
        for preset,profile in pairs(palettes) do
            assert(name(preset) and readable(profile) and type(profile)=="table",
                "expected a preset map keyed by layout ID")
        end
        owner.palettes=palettes
    end
    owner.stage="resolveSurfaces"
    local rows=spec.resolveSurfaces(ctx)
    if owner.retired then return end
    declare(owner,rows)
    owner.stage="bindInvalidation"
    if spec.bindInvalidation then
        local teardown=spec.bindInvalidation(ctx.invalidate,function(...) watch(owner,...) end)
        assert(teardown==nil or type(teardown)=="function","expected a teardown function")
        owner.teardown=teardown
        -- A late binding may unregister itself before returning its cleanup.
        if owner.retired and not deferred[owner] then finish(owner) end
    end
end
local function activate(owner)
    if owner.active or owner.retired then return end
    if (owner.generic or owner.spec.requiresPalettes) and not paletteProvider then
        owner.waitingForPalette=true
        return
    end
    if locked() then deferred[owner]=activate; return end
    deferred[owner],owner.waiting=nil,nil
    local ok,err=pcall(initialize,owner)
    if not ok then retire(owner,owner.stage,err); return end
    if owner.waiting or owner.retired then return end
    owner.active=true
    publish(owner,true)
end

-- A startup callback may register another adapter and rehash the Lua 5.1
-- registry. Finish the scan before calling any adapter. New ones start via
-- registerIntegration, and activate ignores owners retired by an earlier call.
local function activateWaiting(flag)
    local pending={}
    for _,owner in pairs(registry) do
        if owner[flag] then pending[#pending+1]=owner end
    end
    for _,owner in ipairs(pending) do
        if owner[flag] then
            owner[flag]=nil
            activate(owner)
        end
    end
end

-- LoadWith can run before or after the palette TOC. Publish only after
-- the last native registration, independently of sibling discovery.
function A.registerPaletteProvider(version,factory,generic)
    if version~=1 or type(factory)~="function" or paletteProvider then return false end
    if generic~=nil and type(generic)~="function" then return false end
    paletteProvider,genericProvider=factory,generic
    activateWaiting("waitingForPalette")
    return true
end

function A.registerIntegration(id,spec)
    if not name(id) or registry[id] then return nil,"Invalid or duplicate integration ID" end
    if not readable(spec) or type(spec)~="table" or rawget(spec,"apiVersion")~=1 then
        return nil,"Expected apiVersion = 1"
    end
    -- Copy the public declaration before invoking any callback. Changes to
    -- the caller's table cannot bypass validation on a later load event.
    local declaration={}
    for key,value in pairs(spec) do declaration[key]=value end
    spec=declaration
    for _,field in ipairs({"detect","palettes","bindInvalidation"}) do
        if spec[field]~=nil and type(spec[field])~="function" then return nil,"Invalid "..field end
    end
    if type(spec.resolveSurfaces)~="function" then return nil,"Missing resolveSurfaces" end
    local priority=spec.priority
    if priority==nil then priority=0 end
    if not A.finite(priority) or priority%1~=0 then return nil,"Invalid priority" end
    if spec.addon~=nil and not name(spec.addon) then return nil,"Invalid addon folder" end
    if spec.package~=nil and not name(spec.package) then return nil,"Invalid package name" end
    if spec.command and (not name(spec.command) or commands[spec.command] or type(spec.report)~="function"
        or not name(spec.help)) then return nil,"Invalid integration command" end
    if spec.requiresPalettes~=nil and type(spec.requiresPalettes)~="boolean" then
        return nil,"Invalid palette requirement"
    end
    local hero,generic=spec.kind=="hero",spec.kind=="generic"
    if spec.kind~=nil and not (hero or generic) then return nil,"Unknown integration kind" end
    if generic and spec.palettes then return nil,"Generic presets use shared palettes" end
    if hero and not spec.package then return nil,"A fitted integration needs a package name" end
    local owner={id=id,spec=spec,hero=hero,generic=generic,priority=priority,command=spec.command,package=spec.package}
    registry[id],failures[id],failurePackages[id]=owner,nil,nil
    if owner.command then commands[owner.command]=owner end
    if spec.addon then
        owner.cancel=A.whenAddonLoaded(spec.addon,function() activate(owner) end)
    else activate(owner) end
    if owner.retired then return nil,failures[id] end
    return function() retire(owner) end
end
local function requestPackage(folder)
    if A.integrationPackage(folder) then return end
    if locked() then deferred[folder]=requestPackage; return end
    local ok,loaded,reason=pcall(C_AddOns.LoadAddOn,folder)
    if not ok or not loaded then
        record(folder,"load",ok and reason or loaded)
    elseif not A.integrationPackage(folder) then
        failures[folder]="package loaded without registering an integration"
    end
end

function A.resumeIntegrations(login)
    if login then A.discoverIntegrationPackages(requestPackage,record) end
    if locked() then return end
    A.releaseIntegrationPanels()
    -- Loading a package can synchronously register an owner and rehash
    -- this table. Never retain a Lua 5.1 iterator across a callback.
    while not locked() do
        local owner,resume=next(deferred)
        if not owner then break end
        deferred[owner]=nil
        resume(owner)
    end
    if login then activateWaiting("waiting") end
end
function A.integrationLoaded(folder)
    local owner=registry[folder]
    if owner and owner.waiting and not owner.spec.addon then activate(owner) end
end
function A.integrationPackage(folder)
    if not name(folder) then return false end
    for _,owner in pairs(registry) do if owner.package==folder then return true end end
    return false
end

-- nil delegates, false rejects unsafe artwork. A claimed surface with
-- missing art stays idle until its provider publishes the matching preset.
local function anchorable(region)
    if not available(region) then return false end
    if not region.IsAnchoringSecret then return true end
    local restricted=region:IsAnchoringSecret()
    return readable(restricted) and not restricted
end
local function resolve(surface,prepare,ordered)
    local key=surface.id
    local layout,parent,anchor,w,h,blocked,fitted,dormant,alternate
    if surface.resolve then
        layout,parent,anchor,w,h,blocked,fitted,dormant,alternate=surface.resolve(key,surface.lookup,prepare,ordered)
        if not readable(layout) or layout==false then return false,"unsupported artwork" end
        if layout==nil then return end
        assert(name(layout),"invalid layout ID")
        assert(blocked==nil or type(blocked)=="table","invalid class mask")
        assert(dormant==nil or type(dormant)=="boolean","invalid dormant flag")
        if alternate~=nil then
            assert(readable(alternate) and type(alternate)=="table"
                and (alternate.layoutID==nil or name(alternate.layoutID)),"invalid alternate layout")
        end
    else
        parent,anchor=surface.getFrame()
        if not readable(parent) or parent==false then return false,"unavailable frame" end
        if parent==nil then return end
        if not readable(anchor) then return false,"unavailable anchor" end
        if anchor==nil then anchor=parent end
        layout=surface.preset
    end
    if not anchorable(parent) or anchor~=parent and not anchorable(anchor) then
        return false,"restricted anchor"
    end
    if not surface.resolve and anchor.GetRect then
        local _,_,width,height=anchor:GetRect()
        w,h=width,height
        local inset=surface.anchors
        if inset and A.finite(w) and A.finite(h) then
            w,h=w-inset.left-inset.right,h-inset.top-inset.bottom
        end
    end
    if not available(parent) or not parent.GetFrameLevel or not available(anchor) or not anchor.GetRect
        or not A.finite(w) or w<=0 or not A.finite(h) or h<=0 then return false,"invalid geometry" end
    local profile
    if surface.rig then
        profile=surface.lookup(layout,w,h)
        if not profile then return false,"unsupported preset dimensions" end
    else
        local palettes=surface.owner.palettes
        profile=fitted or palettes and palettes[layout] or surface.lookup(layout)
        if not readable(profile) or type(profile)~="table" then return false,"missing preset" end
    end
    if not (prepare and dormant) and not A.profileAnchorVisible(key,parent,anchor,profile,surface) then
        return false,"hidden frame"
    end
    if not surface.resolve and surface.visible then
        local visible=surface.visible(parent,anchor,layout,profile)
        if not readable(visible) or not visible then return false,"visibility rejected" end
    end
    return parent,anchor,profile,w,h,layout,blocked,dormant,alternate
end
function A.resolveIntegration(key,prepare,ordered)
    if locked() then return false end
    if prepare then idle[key]=nil end
    for _,surface in ipairs(routes[key]) do
        local owner=surface.owner
        if owner.active then
            local ok,parent,anchor,profile,w,h,layout,blocked,dormant,alternate=
                pcall(resolve,surface,prepare,ordered)
            if not ok then
                retire(owner,"resolve "..key,parent,prepare and key)
            elseif owner.active and parent==false then
                if prepare then idle[key]=owner.id.." · "..anchor end
                return false
            elseif owner.active and parent then
                return parent,anchor,profile,w,h,layout,nil,blocked,dormant,alternate,surface
            end
        end
    end
end
function A.integrationFailed(surface,stage,reason)
    retire(surface.owner,stage.." "..surface.id,reason)
end
function A.integrationVisible(surface,...)
    if not surface.owner.active then return false end
    if not surface.visible then return true end
    local ok,visible,contour=pcall(surface.visible,...)
    if not ok then retire(surface.owner,"visibility "..surface.id,visible); return false end
    return readable(visible) and visible,contour
end

local function waitingReason(owner)
    if owner.waitingForPalette then return owner.id.." is waiting for shared palettes." end
    if deferred[owner] then return owner.id.." is waiting for combat to end." end
end
-- A registration can fail after RegisterIntegration has returned, including
-- while cleanup is deferred in combat. Expose status without resolving frames.
function A.integrationState(id)
    if not name(id) then return end
    local owner=registry[id]
    if owner then
        if owner.active then return "ACTIVE" end
        return "WAITING",waitingReason(owner)
    end
    if failures[id] then return "FAILED",failures[id] end
    return "STOPPED"
end
function A.integrationDiagnostics(report,failed)
    for folder,host in pairs(A.integrationHosts) do
        local status=deferred[folder] and "WAITING FOR COMBAT" or failures[folder] and "FAILED"
        for _,package in pairs(failurePackages) do
            if package==folder then status="FAILED"; break end
        end
        for _,owner in pairs(registry) do
            if owner.package==folder then
                status=owner.active and "ACTIVE" or waitingReason(owner) or "WAITING"
                break
            end
        end
        report(folder,host,status)
    end
    for id,message in pairs(failures) do failed(id.." · "..message) end
    return paletteProvider~=nil
end

function A.integrationIdleReason(key)
    return idle[key]
end

-- A hidden or disabled surface may have no prepared panel. Read its first
-- declared route without invoking the host, fitting a rig or copying artwork.
function A.integrationEffects(key,classes)
    local list=routes[key]
    local surface=list and list[1]
    if not surface then return end
    local caps=surface.capabilities
    if surface.rig then
        for _,profile in ipairs(surface.rig) do A.collectProfileEffects(classes,profile,caps) end
    elseif surface.preset then
        local palettes=surface.owner.palettes
        local profile=palettes and rawget(palettes,surface.preset) or A.profileForLayout(key,surface.preset)
        if profile then A.collectProfileEffects(classes,profile,caps) end
    else
        -- Fitted adapters select a layout only when the layout queue runs.
        return false,caps
    end
    return true
end

function A.integrationStatus(say)
    for _,owner in pairs(registry) do
        local reason=waitingReason(owner)
        if reason then say(reason) end
    end
    for id,message in pairs(failures) do say("Integration "..id.." disabled · "..message) end
    for key in pairs(routes) do
        local renderer=A.profileRenderer
        local owner=A.explicitWeatherTarget(key) and "explicit" or renderer:boundIntegration(key)
        local layout=renderer:boundLayout(key)
        if layout then say(key.." · "..(owner or "native").." · "..layout)
        else
            local reason=idle[key] or "no matching visible frame"
            if owner=="explicit" then reason="explicit override has no matching frame"
            elseif owner then reason=owner.." · prepared panel hidden" end
            say(key.." · idle · "..reason)
        end
    end
end
function A.integrationHelp(say)
    for cmd,owner in pairs(commands) do
        if owner.active then say("/skycoat "..cmd.." · "..owner.spec.help) end
    end
end
function A.integrationCommand(cmd,say)
    local owner=commands[cmd]
    if not owner then return false end
    if not owner.active then say(waitingReason(owner) or owner.id.." is not loaded."); return true end
    local ok,err=pcall(owner.spec.report,say)
    if not ok then retire(owner,"report",err) end
    return true
end
