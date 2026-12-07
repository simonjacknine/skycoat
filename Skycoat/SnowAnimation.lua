local _, A = ...
local abs, min, max = math.abs, math.min, math.max

-- Only one Blizzard tracker owns native regions. The driver checks this guard
-- once per frame while they are playing, even between ordinary weather ticks.
local playing=0
local activeEdge
local trackerKey={tracker=true}
local function editing()
    return EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive()
end

local function guardCurrent(g)
    if not A.edgeVisible(g.owner) or not A.edgeVisible(g.anchor) then return false end
    local anchor=g.anchor
    local ax,ay=anchor:GetCenter()
    local scale,parent=anchor:GetEffectiveScale(),UIParent:GetEffectiveScale()
    if not (A.finite(ax) and A.finite(ay) and A.finite(scale) and scale>0
        and A.finite(parent) and parent>0) then return false end
    local w,h=anchor:GetSize()
    local ratio=scale/parent
    if not (A.finite(w) and A.finite(h)) or w~=g.width or h~=g.height or ratio~=g.scale
        or ax*ratio~=g.screenX or ay*ratio~=g.screenY then return false end
    local top=g.groups.top[1]
    local left,right=min(top.x1,top.x2),max(top.x1,top.x2)
    -- Only a newly occupied portion of the top band can invalidate a flight.
    -- Read each known HUD obstacle once across *all* flakes. Hidden controls
    -- are included, and moving distant frames need no geometry rebuild.
    for _,entry in ipairs(g.trackerGuard) do
        local obj=entry.object
        if obj.IsForbidden and obj:IsForbidden() then return false end
        local shown=obj:IsVisible()
        if issecretvalue and issecretvalue(shown) then return false end
        if shown then
            local alpha=obj.GetEffectiveAlpha and obj:GetEffectiveAlpha() or obj:GetAlpha()
            if not A.finite(alpha) then return false end
            if alpha>.002 then
                local x,y,width,height=obj:GetRect()
                local os=obj:GetEffectiveScale()
                if not (A.finite(x) and A.finite(y) and A.finite(width) and width>=0
                    and A.finite(height) and height>=0 and A.finite(os) and os>0) then return false end
                local k,pad=os/scale,entry.pad
                local l,b=x*k-ax-pad,y*k-ay-pad
                local r,t=(x+width)*k-ax+pad,(y+height)*k-ay+pad
                if l<right and r>left and b<top.y1+A.maxOverhang and t>top.y1 then
                    local box=entry.box
                    if not box or l<box.left or r>box.right or b<box.bottom or t>box.top then return false end
                end
            end
        end
    end
    return true
end

function A.trackerFlightGeometryReady(edge)
    local g=edge.geom
    -- Unsupported geometry uses the ordinary statically clipped Lua pose.
    if not g or not g.trackerGuard or g.movingObstacles or not g.groups.top[1]
        or (InCombatLockdown and InCombatLockdown()) or editing() then return true end
    local now=GetTime()
    if g.snowGuardAt~=now then
        local ok,clear=pcall(guardCurrent,g)
        g.snowGuardAt,g.snowGuardClear=now,ok and clear
        if not g.snowGuardClear and A.onUIAdapterChanged then A.onUIAdapterChanged(trackerKey) end
    end
    return g.snowGuardClear
end

function A.hasTrackerFlights()
    return playing>0
end

function A.guardTrackerFlights()
    local edge=activeEdge
    if playing==0 or not edge then return false end
    if (InCombatLockdown and InCombatLockdown()) or editing() or not A.trackerFlightGeometryReady(edge) then
        for _,r in pairs(edge.pool.flakes) do
            if r.snowLease then
                A.stopNativeSnowflake(r)
                r.t:Hide()
                r.shown=false
            end
        end
    end
    return playing>0
end

local function endLease(r)
    r.snowLease=nil
    playing=playing-1
    if playing==0 then activeEdge=nil end
end

-- One short linear section at a time approximates the small sine in the
-- horizontal drift. Endpoints and the fade envelope come from the Lua flight.
-- The collision bound encloses the *entire* curved flight, including its quad.
local function eligible(edge, instance)
    local g=edge.geom
    local top=g and g.groups and g.groups.top
    return instance.nativeAllowed and edge.key=="tracker" and g and not g.provider
        and not g.uiShape and not g.unsafe and not g.rotating and not g.mask
        and g.trackerGuard and not g.movingObstacles and not edge.sectionBounds and top and #top==1
        and top[1].nx==0 and top[1].ny==1 and not top[1].r
        and not (InCombatLockdown and InCombatLockdown())
        and not editing() and not (A.liveWorkPending and A.liveWorkPending())
        and A.trackerFlightGeometryReady(edge)
end

function A.stopNativeSnowflake(r)
    if not r or not r.snowLease then return end
    endLease(r) -- Stop can dispatch scripts synchronously.
    local group=r.snowGroup
    pcall(group.SetScript,group,"OnFinished",nil)
    pcall(group.Stop,group)
end

function A.nativeSnowflakeHit(r)
    return not r.snowLease
end

function A.keepNativeSnowflake(edge,instance,i,flight,seed,phase,speed,u,size,rise,peak,variant,wind,loop,q)
    local r=edge.pool.flakes and edge.pool.flakes[i]
    local f=r and r.snowLease
    if not f then return end
    if eligible(edge,instance) and f.instance==instance and f.geom==edge.geom and f.flight==flight
        and f.seed==seed and f.u==u and f.size==size and f.rise==rise and f.peak==peak
        and f.variant==variant and f.wind==wind and f.speed==speed and f.loop==loop and f.q==q
        and phase>=f.phase and phase<f.finish
        and abs(phase-f.phase-(GetTime()-f.start)*speed)<.012 then
        return r
    end
    A.stopNativeSnowflake(r)
end

local function configure(r,f)
    if not r.snowGroup then
        local group=r.t:CreateAnimationGroup()
        r.snowGroup=group
        if A.countBenchmark then A.countBenchmark("Snow animation groups",1) end
        r.snowMove=group:CreateAnimation("Translation")
        r.snowFade=group:CreateAnimation("Alpha")
        r.snowMove:SetOrder(1)
        r.snowFade:SetOrder(1)
    end
    local group=r.snowGroup
    if type(group.Stop)~="function" then error("AnimationGroup lacks Stop") end
    r.snowMove:SetOffset(f.x-r.x,f.y-r.y)
    r.snowMove:SetDuration(f.duration)
    r.snowFade:SetFromAlpha(r.alpha)
    r.snowFade:SetToAlpha(f.alpha)
    r.snowFade:SetDuration(f.duration)
    local function finish()
        if r.snowLease~=f then return end
        local clear=eligible(f.edge,f.instance) and f.edge.geom==f.geom
        endLease(r)
        group:SetScript("OnFinished",nil)
        if not clear then
            r.t:Hide()
            r.shown=false
            return
        end
        -- WoW restores the underlying quad after playback. Hold the endpoint
        -- until the next sample from the common driver.
        r.t:SetPoint("CENTER",r.owner,"CENTER",f.x,f.y)
        r.t:SetAlpha(f.alpha)
        r.x,r.y,r.alpha=f.x,f.y,f.alpha
        if f.alpha<.007 then r.t:Hide(); r.shown=false end
    end
    group:SetScript("OnFinished",function()
        if A.measureBenchmarkRoot then A.measureBenchmarkRoot("Snow animation completion",finish)
        else finish() end
    end)
    group:Play()
    if A.countBenchmark then A.countBenchmark("Snow animation starts",1) end
end

function A.nativeSnowflake(edge,instance,i,r,flight,seed,phase,speed,u,size,rise,peak,variant,wind,loop,q)
    if not r or r.snowUnavailable or not eligible(edge,instance) or not r.t.CreateAnimationGroup
        or not A.finite(speed) or speed<=0 or not q or rise>A.maxOverhang-size then return end
    local g=edge.geom
    local spread=abs(.018*wind)+.007
    local x1,y,_,_,w=A.edgePoint(g,"top",u-spread,size)
    local x2=A.edgePoint(g,"top",u+spread,size)
    if not edge:clearQuad((x1+x2)*.5,y+(size+rise)*.5,0,1,abs(x2-x1)+w,size+rise) then return end
    local finish=min(1,phase+.20,phase<.17 and .17 or phase<.83 and .83 or 1)
    local duration=(finish-phase)/speed
    if duration<.025 then return end
    local drift=(.018*wind+.007*math.sin(2*math.pi*finish+q))*(1-finish)
    local x=A.edgePoint(g,"top",u+drift,size)
    local lease={edge=edge,instance=instance,geom=g,flight=flight,seed=seed,u=u,size=size,rise=rise,
        peak=peak,variant=variant,wind=wind,speed=speed,loop=loop,q=q,phase=phase,
        finish=finish,start=GetTime(),duration=duration,x=x,y=y+size*.5+(1-finish)*rise,
        alpha=max(0,min(1,peak*min(1,finish/.17,(1-finish)/.17)))}
    r.snowLease=lease
    activeEdge,playing=edge,playing+1
    if not pcall(configure,r,lease) then
        if r.snowGroup then A.stopNativeSnowflake(r) else endLease(r) end
        r.snowUnavailable=true
        return
    end
    return r
end
