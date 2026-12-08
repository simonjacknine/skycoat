local _, A = ...
local min,max,sqrt=math.min,math.max,math.sqrt

local function readPointer()
    if type(GetCursorPosition)~="function" or (IsCursorVisible and not IsCursorVisible())
        or (IsMouseButtonDown and IsMouseButtonDown()) or (IsMouselooking and IsMouselooking())
        or (GetCursorInfo and GetCursorInfo()) then return end
    local x,y=GetCursorPosition()
    local scale=UIParent:GetEffectiveScale()
    if A.finite(x) and A.finite(y) and A.finite(scale) and scale>0 then return x,y,scale end
end

local function foreground()
    if GetMouseFoci then return GetMouseFoci()[1] end
end
local function belongsTo(focus,owner)
    if not focus or focus==WorldFrame or focus==UIParent then return true end
    -- Native unit buttons are themselves valid owners. Their small child
    -- buttons as well as unrelated open windows keep the normal interaction.
    local node=owner
    while node and node~=UIParent do
        if node==focus then return true end
        node=node:GetParent()
    end
    node=focus
    while node and node~=UIParent do
        if node==owner then return true end
        if not node.GetParent or (node.IsForbidden and node:IsForbidden()) then return false end
        local kind=node:GetObjectType()
        if kind=="Button" or kind=="CheckButton" then return false end
        node=node:GetParent()
    end
    return false
end

local function localSegment(edge,ax,ay,bx,by,tick)
    local g=edge.geom
    if not g or not edge.frame:IsShown() then return end
    local cx,cy=g.anchor:GetCenter()
    local k=g.anchor:GetEffectiveScale()
    if not (A.finite(cx) and A.finite(cy) and A.finite(k) and k>0) then return end
    ax,ay,bx,by=ax/k-cx,ay/k-cy,bx/k-cx,by/k-cy
    local margin=(edge.profile and edge.profile.reach or A.maxOverhang)+3
    local w,h=g.width*.5+margin,g.height*.5+margin
    if min(ax,bx)>w or max(ax,bx)<-w or min(ay,by)>h or max(ay,by)<-h then return end
    if not edge:needsLayout() and A.sourceVisibleAt(edge,tick) then return ax,ay,bx,by end
end

local layoutCheck={snapshot={}}
local function disarm(r)
    r.pointer=nil
    if r.brushPointer then r.brushPointer.x=nil end
end
function A.pollBrush(r,options,now,tick)
    if r.paused or r.combat or (InCombatLockdown and InCombatLockdown()) then
        disarm(r)
        return false
    end
    local p=r.pointer
    if p and now+.000001<p.nextSample then return false end
    local state=r.mode=="live" and r.real or r.sim
    if state.snow+state.wet+state.dust+state.fall+state.rain+state.blow+state.condensation
        +state.drift+(state.runoffActive or 0)<=.0005 then disarm(r); return false end
    if not p then
        p=r.brushPointer or {}
        r.brushPointer,r.pointer=p,p
        p.x=nil
    end
    p.nextSample=now+1/45
    local ok,x,y,scale=pcall(readPointer)
    if not ok or not x then p.x=nil; return false end
    if not p.x or p.scale~=scale or now-p.sampled>.22 then
        p.x,p.y,p.at,p.sampled,p.scale=x,y,now,now,scale
        return false
    end
    p.sampled=now
    local fromX,fromY,dt=p.x,p.y,now-p.at
    local dx,dy=(x-fromX)/scale,(y-fromY)/scale
    local distSq=dx*dx+dy*dy
    if distSq<4 then
        if distSq==0 or dt>.18 then p.x,p.y,p.at=x,y,now end
        return false
    end
    p.x,p.y,p.at=x,y,now
    if dt<=0 or dt>.22 or distSq>min(190,40+2400*dt)^2 then return false end
    local distance=sqrt(distSq)
    local force=min(1,.27+distance/dt/520+distance/95)
    local clock=A.effectClock(now)
    local changed,checked,focus=false,false,nil
    local blocked,exposed=false,false
    layoutCheck.ui=nil
    for _,key in ipairs(A.edgeKeys) do
        local edge=r.edges[key]
        if options[A.moduleSettingKey(key)] and edge.active then
            local valid,ax,ay,bx,by=pcall(localSegment,edge,fromX,fromY,x,y,tick)
            if valid and ax then
                if not checked then
                    local known
                    known,focus=pcall(foreground)
                    if not known then p.x=nil; return false end
                    checked=true
                end
                local readable,allowed=pcall(belongsTo,focus,edge.geom.owner)
                if readable and allowed then
                    exposed=true
                    if edge:brush(state,r.surfaces[key],ax,ay,bx,by,force,options.reduced,clock,layoutCheck,tick) then changed=true end
                else
                    blocked=true
                end
            end
        end
    end
    -- Crossing out of an occluding window starts a new stroke.
    if blocked and not exposed then p.x=nil end
    return changed
end
