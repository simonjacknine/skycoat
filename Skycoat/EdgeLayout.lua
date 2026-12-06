local _, A = ...
local abs, min, max = math.abs, math.min, math.max
A.moduleNames={minimap="Minimap",tracker="Questtracker",player="Spieler",target="Ziel",actionbar="Aktionsleiste",
    next="Next!",nextbar="Next! Zielleiste"}

function A.edgeVisible(obj)
    if not obj or (obj.IsForbidden and obj:IsForbidden()) then return false end
    local shown=obj:IsVisible()
    if (issecretvalue and issecretvalue(shown)) or not shown then return false end
    local alpha=obj.GetEffectiveAlpha and obj:GetEffectiveAlpha() or obj:GetAlpha()
    return A.finite(alpha) and alpha>.002
end
function A.edgeAtlas(obj)
    if not obj or not obj.GetAtlas then return end
    local name=obj:GetAtlas()
    if (not issecretvalue or not issecretvalue(name)) and type(name)=="string" then return name:lower() end
end

-- Read positions in one coordinate system, including independently scaled button
-- containers in Edit Mode. The resulting box is local to the decorative anchor.
function A.edgeBox(obj,anchor,pad)
    if not obj or not anchor or not obj.GetRect or (obj.IsForbidden and obj:IsForbidden()) then return end
    local x,y,w,h=obj:GetRect()
    local ax,ay=anchor:GetCenter()
    local os,as=obj:GetEffectiveScale(),anchor:GetEffectiveScale()
    if not (A.finite(x) and A.finite(y) and A.finite(w) and A.finite(h) and A.finite(ax) and A.finite(ay)
        and A.finite(os) and A.finite(as) and as>0 and os>0 and w>=0 and h>=0) then return end
    local k=os/as
    pad=pad or 0
    return {left=x*k-ax-pad,bottom=y*k-ay-pad,right=(x+w)*k-ax+pad,top=(y+h)*k-ay+pad}
end

local function block(geom,obj,pad)
    if not obj then return end
    if obj.IsForbidden and obj:IsForbidden() then geom.unsafe=true; return end
    local shown=obj:IsVisible()
    if issecretvalue and issecretvalue(shown) then geom.unsafe=true; return end
    if not shown then return end
    local alpha=obj.GetEffectiveAlpha and obj:GetEffectiveAlpha() or obj:GetAlpha()
    if not A.finite(alpha) then geom.unsafe=true; return end
    if alpha<=.002 then return end
    local b=A.edgeBox(obj,geom.anchor,pad)
    if not b then geom.unsafe=true; return end
    local w,h=geom.anchor:GetSize()
    -- Far-away known HUD modules need no per-sprite collision checks.
    if b.left<w*.5+44 and b.right>-w*.5-44 and b.bottom<h*.5+44 and b.top>-h*.5-44 then
        geom.blocks[#geom.blocks+1]=b
    end
end
-- Detached labels and controls that cross an adapter's bounds also occlude
-- other modules. The anchor already protects the space within its own bounds.
function A.uiBlock(g,obj,pad)
    local before=#g.blocks
    block(g,obj,pad)
    if #g.blocks==before then return end
    local b=g.blocks[#g.blocks]
    local w,h=g.anchor:GetSize()
    if b.left < -w/2 or b.right > w/2 or b.bottom < -h/2 or b.top > h/2 then
        g.obstacles=g.obstacles or {}
        g.obstacles[#g.obstacles+1]=obj
    end
end

local function mapControls(geom,host,...)
    for i=1,select("#",...) do
        local obj=select(i,...)
        if obj~=host and not A.ownedFrames[obj] then
            if obj.IsForbidden and obj:IsForbidden() then geom.unsafe=true; return end
            if obj:GetObjectType()=="Button" or obj:IsMouseEnabled() then block(geom,obj,2) end
        end
    end
end
local function mapRegions(geom,host,...)
    for i=1,select("#",...) do
        local r=select(i,...)
        if r~=MinimapCompassTexture and r~=MinimapCompassTextureUnderlay and r~=host.StaticOverlayTexture then block(geom,r,1.5) end
    end
end
local function mapLayout(host,anchor,arcs)
    local g={owner=host,anchor=anchor,segments={},blocks={},rotating=anchor==MinimapCompassTextureUnderlay}
    local w,h=anchor:GetSize()
    for i,arc in ipairs({{14,75,"top"},{105,161,"top"},{201,256,"bottom"},{280,293,"bottom"}}) do
        if math.floor(arcs/2^(i-1))%2==1 then
            g.segments[#g.segments+1]={cx=0,cy=-.012*h,r=w*.456,
                a=math.rad(arc[1]),b=math.rad(arc[2]),face=arc[3]}
        end
    end
    mapControls(g,host,Minimap:GetChildren()); mapControls(g,host,host:GetChildren())
    mapRegions(g,host,Minimap:GetRegions()); mapRegions(g,host,host:GetRegions())
    block(g,MinimapCluster.ZoneTextButton,2); block(g,MinimapCluster.Tracking,2)
    block(g,GameTimeFrame,2); block(g,AddonCompartmentFrame,2)
    return g
end
local function headerLayout(host,anchor)
    local w,h=anchor:GetSize()
    local g={owner=host,anchor=anchor,blocks={},segments={
        {x1=-.425*w,y1=.445*h,x2=.265*w,y2=.445*h,nx=0,ny=1,face="top"},
        {x1=-.425*w,y1=-.365*h,x2=.265*w,y2=-.365*h,nx=0,ny=-1,face="bottom"},
    }}
    block(g,host.Text,1); block(g,host.MinimizeButton,2); block(g,host.FilterButton,2)
    local module=host:GetParent()
    block(g,module.ContentsFrame,1)
    if ObjectiveTrackerFrame and ObjectiveTrackerFrame.Header~=host then block(g,ObjectiveTrackerFrame.Header,1) end
    -- Reserve actual neighbouring tracker modules, e.g. a quest title just above
    -- this category. This bounded scan runs only during a geometry refresh.
    local container=ObjectiveTrackerFrame
    if A.edgeVisible(container) and container.GetChildren then
        local function adjacent(...)
            for i=1,select("#",...) do
                local child=select(i,...)
                if child~=module and child~=host and not A.ownedFrames[child] then
                    if child.Header then block(g,child.Header,1); block(g,child.ContentsFrame,1) end
                end
            end
        end
        adjacent(container:GetChildren())
    end
    return g
end

local function trackerContents(g)
    local container=ObjectiveTrackerFrame
    if not A.edgeVisible(container) then return end
    block(g,container.Header,2)
    -- The tracker can own a tall, mostly empty layout rectangle. Its visible
    -- headers and actual content frames are the areas occupied by quest text.
    local function modules(...)
        for i=1,select("#",...) do
            local module=select(i,...)
            if A.edgeVisible(module) and module.Header then
                block(g,module.Header,2)
                block(g,module.ContentsFrame,2)
            end
        end
    end
    modules(container:GetChildren())
end

local function resolve(key,host,art,arcs,ui)
    local g
    if ui[key] then g=ui[key].geometry
    elseif key=="minimap" then if art then g=mapLayout(host,art,arcs) end
    elseif key=="tracker" then if art then g=headerLayout(host,art) end
    elseif key=="actionbar" then g=A.actionEdges()
    elseif key=="player" or key=="target" then g=A.unitEdges(key) end
    if not g or not A.edgeVisible(g.anchor) or not A.edgeVisible(g.owner) then return end
    if g.provider and not A.edgeBox(g.anchor,g.anchor) then return end
    if key~="minimap" then block(g,MinimapBackdrop,2) end
    if key~="tracker" then trackerContents(g) end
    if key~="player" then block(g,PlayerFrame,2) end
    if key~="target" then block(g,TargetFrame,2) end
    if key~="actionbar" then block(g,MainActionBar,2) end
    block(g,BuffFrame,2); block(g,DebuffFrame,2); block(g,PlayerCastingBarFrame,2)
    block(g,TalkingHeadFrame,2); block(g,BossBanner,2)
    for _,other in ipairs(A.moduleKeys) do
        if other~=key and ui[other] then
            for _,anchor in ipairs(ui[other].obstacles) do
                if anchor~=g.anchor and anchor~=g.owner then block(g,anchor,2) end
            end
        end
    end
    if g.unsafe or #g.segments==0 then return end
    g.anchorAtlas=A.edgeAtlas(g.anchor)
    g.scale=g.anchor:GetEffectiveScale()/UIParent:GetEffectiveScale()
    g.width,g.height=g.anchor:GetSize()
    if not (A.finite(g.scale) and g.scale>0 and A.finite(g.width) and g.width>0 and A.finite(g.height) and g.height>0) then return end
    g.groups={top={},bottom={},side={},all={}}
    for _,seg in ipairs(g.segments) do
        local len
        if seg.r then len=(seg.b-seg.a)*seg.r
        else
            local dx,dy=seg.x2-seg.x1,seg.y2-seg.y1
            len=math.sqrt(dx*dx+dy*dy)
        end
        if len>1 then
            seg.len=len
            for _,group in ipairs({g.groups[seg.face],g.groups.all}) do
                group[#group+1]=seg
                group.length=(group.length or 0)+len
            end
        end
    end
    if #g.groups.all>0 then return g end
end
function A.resolveEdges(key,host,art,arcs,ui)
    local ok,g=pcall(resolve,key,host,art,arcs,ui or A.inspectUI())
    if ok then return g end
end

local segmentFields={"x1","y1","x2","y2","nx","ny","r","a","b","cx","cy","face"}
local boxFields={"left","bottom","right","top"}
local function equalList(a,b,fields)
    if #a~=#b then return false end
    for i,row in ipairs(a) do
        for _,k in ipairs(fields) do
            local x,y=row[k],b[i][k]
            if x~=y and (type(x)~="number" or type(y)~="number" or abs(x-y)>.025) then return false end
        end
    end
    return true
end
function A.sameEdges(a,b)
    return a and b and a.anchor==b.anchor and a.owner==b.owner and a.anchorAtlas==b.anchorAtlas
        and a.provider==b.provider and a.uiShape==b.uiShape and a.innerRadius==b.innerRadius
        and a.rotating==b.rotating and a.scale==b.scale and a.width==b.width and a.height==b.height
        and equalList(a.segments,b.segments,segmentFields) and equalList(a.blocks,b.blocks,boxFields)
end

-- Sample a position by length, keeping the complete sprite inside the segment's
-- ends. The normal points into the free space. Tangency keeps the map disk clear.
function A.edgePoint(g,face,position,width)
    local group=g.groups[face]
    if not group or #group==0 then return end
    local at=min(.999999,max(0,position))*group.length
    for i,seg in ipairs(group) do
        if at<=seg.len or i==#group then
            width=min(width,seg.len*.95)
            local u=(width*.5+max(0,seg.len-width)*min(1,at/seg.len))/seg.len
            if seg.r then
                local a=seg.a+(seg.b-seg.a)*u
                local nx,ny=math.cos(a),math.sin(a)
                return seg.cx+seg.r*nx,seg.cy+seg.r*ny,nx,ny,width
            end
            return seg.x1+(seg.x2-seg.x1)*u,seg.y1+(seg.y2-seg.y1)*u,seg.nx,seg.ny,width
        end
        at=at-seg.len
    end
end

-- Separating axes for an oriented sprite against every protected rectangle.
-- Testing the full quad also protects antialiased edge pixels and highlights.
function A.edgeClear(g,cx,cy,nx,ny,hw,hh)
    if g.innerRadius then
        -- Closest point of the rotated sprite to the center of the map.
        local u=max(0,abs(cx*ny-cy*nx)-hw)
        local v=max(0,abs(cx*nx+cy*ny)-hh)
        if u*u+v*v<g.innerRadius*g.innerRadius then return false end
    end
    local dx=abs(ny)*hw+abs(nx)*hh
    local dy=abs(nx)*hw+abs(ny)*hh
    for _,b in ipairs(g.blocks) do
        if cx+dx>b.left and cx-dx<b.right and cy+dy>b.bottom and cy-dy<b.top then
            local ex,ey=(b.right-b.left)*.5,(b.top-b.bottom)*.5
            local x,y=cx-(b.left+b.right)*.5,cy-(b.top+b.bottom)*.5
            if abs(x*ny-y*nx)<hw+ex*abs(ny)+ey*abs(nx)
                and abs(x*nx+y*ny)<hh+ex*abs(nx)+ey*abs(ny) then return false end
        end
    end
    return true
end
