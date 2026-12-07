local _, A = ...
local abs, min, max = math.abs, math.min, math.max
local function readable(value) return not issecretvalue or not issecretvalue(value) end
local function frame(value)
    return readable(value) and (type(value)=="table" or type(value)=="userdata")
end
local function blockedFrame(obj)
    local forbidden=obj.IsForbidden and obj:IsForbidden()
    return not readable(forbidden) or forbidden
end
A.moduleNames={minimap="Minimap",tracker="Quest Tracker",player="Player Frame",target="Target Frame",actionbar="Action Bars",xp="Experience Bar",
    next="Next!",nextbar="Next! Objective Bar"}

function A.edgeVisible(obj)
    if not frame(obj) or blockedFrame(obj) then return false end
    local shown=obj:IsVisible()
    if (issecretvalue and issecretvalue(shown)) or not shown then return false end
    local alpha=obj.GetEffectiveAlpha and obj:GetEffectiveAlpha() or obj:GetAlpha()
    return A.finite(alpha) and alpha>.002
end
function A.edgeAtlas(obj)
    if not frame(obj) or blockedFrame(obj) or not obj.GetAtlas then return end
    local name=obj:GetAtlas()
    if (not issecretvalue or not issecretvalue(name)) and type(name)=="string" then return name:lower() end
end

-- Read positions in one coordinate system, including independently scaled button
-- containers in Edit Mode. The resulting box is local to the decorative anchor.
function A.edgeBox(obj,anchor,pad)
    if not frame(obj) or not frame(anchor) or blockedFrame(obj) or blockedFrame(anchor) or not obj.GetRect then return end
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
    if not readable(obj) then geom.unsafe=true; return end
    if not obj then return end
    if not frame(obj) or blockedFrame(obj) then geom.unsafe=true; return end
    local guard
    if geom.trackerGuard then
        local candidates=geom.trackerGuard
        if #candidates<32 then
            guard={object=obj,pad=pad}
            candidates[#candidates+1]=guard
        else
            geom.movingObstacles=true
        end
    end
    local shown=obj:IsVisible()
    if issecretvalue and issecretvalue(shown) then geom.unsafe=true; return end
    if not shown then return end
    local alpha=obj.GetEffectiveAlpha and obj:GetEffectiveAlpha() or obj:GetAlpha()
    if not A.finite(alpha) then geom.unsafe=true; return end
    if alpha<=.002 then return end
    local b=A.edgeBox(obj,geom.anchor,pad)
    if not b then geom.unsafe=true; return end
    local w,h=geom.anchor:GetSize()
    if not (A.finite(w) and A.finite(h)) then geom.unsafe=true; return end
    -- Far-away known HUD modules need no per-sprite collision checks.
    if geom.disks and not geom.portraitRim or b.left<w*.5+44 and b.right>-w*.5-44 and b.bottom<h*.5+44 and b.top>-h*.5-44 then
        geom.blocks[#geom.blocks+1]=b
        if guard then guard.box=b end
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

-- Keep the broad texture mask for paint on the native atlas. Outer deposits
-- have individual quads and can use even the free part of an occupied arc.
-- The short upper/lower tangent of an icon also supplies a ledge of its own.
function A.mapControl(g,obj)
    local start=#g.blocks
    A.uiBlock(g,obj,2)
    local box=g.blocks[start+1]
    if not box or not (obj.icon or obj.Icon or obj.GetNormalTexture and obj:GetNormalTexture()) then return end
    local w,h=box.right-box.left,box.top-box.bottom
    if w<14 or h<14 or w>54 or h>54 or abs(w-h)>4 then return end
    local x,y=(box.left+box.right)/2,(box.bottom+box.top)/2
    local aw,ah=g.anchor:GetSize()
    local round=g.rotating or g.uiShape=="round" or not g.uiShape
    local d=round and math.sqrt((2*x/aw)^2+(2*y/ah)^2) or max(abs(2*x/aw),abs(2*y/ah))
    if d<.73 or d>1.22 then return end
    local half=w*.23
    local function ledge(height,normal,face)
        g.segments[#g.segments+1]={x1=x-half,x2=x+half,y1=height,y2=height,nx=0,ny=normal,face=face}
    end
    if y>=-h*.5 then ledge(box.top+.05,1,"top") end
    if y<=h*.5 then
        ledge(box.bottom-.05,-1,"bottom")
        g.mapLips=g.mapLips or {}
        g.mapLips[#g.mapLips+1]=box
    end
end

local function mapControls(geom,host,...)
    for i=1,select("#",...) do
        local obj=select(i,...)
        if obj~=host and not A.ownedFrames[obj] then
            if obj.IsForbidden and obj:IsForbidden() then geom.unsafe=true; return end
            local kind=obj:GetObjectType()
            if kind=="Button" or kind=="CheckButton" or obj:IsMouseEnabled() then A.mapControl(geom,obj) end
        end
    end
end
local function mapRegions(geom,host,...)
    for i=1,select("#",...) do
        local r=select(i,...)
        if r~=MinimapCompassTexture and r~=MinimapCompassTextureUnderlay and r~=host.StaticOverlayTexture then block(geom,r,1.5) end
    end
end
-- UIMinimapC60 (8026705) has a centered 253-square tile in both modes.
-- Away from the north pointer, the bronze spans radii 96 to 104 texels.
-- The older rectangular atlas has a lower center and different padding.
function A.mapRim(w,h)
    if abs(w-h)<=1 then return w*102/253,0 end
    return w*.456,-.012*h
end
local function mapLayout(host,anchor,arcs)
    local g={owner=host,anchor=anchor,segments={},blocks={},rotating=anchor==MinimapCompassTextureUnderlay}
    local radius,cy=A.mapRim(anchor:GetSize())
    for i,arc in ipairs({{14,75,"top"},{105,161,"top"},{201,256,"bottom"},{280,293,"bottom"}}) do
        if math.floor(arcs/2^(i-1))%2==1 then
            g.segments[#g.segments+1]={cx=0,cy=cy,r=radius,
                a=math.rad(arc[1]),b=math.rad(arc[2]),face=arc[3]}
        end
    end
    if #g.segments==0 then return end
    mapControls(g,host,Minimap:GetChildren()); mapControls(g,host,host:GetChildren())
    mapRegions(g,host,Minimap:GetRegions()); mapRegions(g,host,host:GetRegions())
    block(g,MinimapCluster.ZoneTextButton,2); block(g,MinimapCluster.Tracking,2)
    block(g,GameTimeFrame,2); block(g,AddonCompartmentFrame,2)
    local landing=ExpansionLandingPageMinimapButton
    if A.edgeVisible(landing) then block(g,landing.AlertText,2); block(g,landing.AlertBG,2) end
    return g
end
local function headerLayout(host,anchor)
    local w,h=anchor:GetSize()
    local trackerGuard=A.runtime and A.runtime.nativeTrackerRequested and {} or nil
    local g={owner=host,anchor=anchor,blocks={},trackerGuard=trackerGuard,segments={
        {x1=-.425*w,y1=.35*h,x2=.265*w,y2=.35*h,nx=0,ny=1,face="top"},
        {x1=-.425*w,y1=-.35*h,x2=.265*w,y2=-.35*h,nx=0,ny=-1,face="bottom"},
    }}
    block(g,host.Text,1); block(g,host.MinimizeButton,2); block(g,host.FilterButton,2)
    -- Expanded sections below All Objectives may occupy the lower ledge.
    local container=host:GetParent()
    if A.edgeVisible(container) and container.GetChildren then
        local function adjacent(...)
            for i=1,select("#",...) do
                local child=select(i,...)
                if child~=host and not A.ownedFrames[child] then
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

local segmentFields={"x1","y1","x2","y2","nx","ny","r","a","b","cx","cy","face","room","len"}
local boxFields={"left","bottom","right","top"}
local diskFields={"x","y","r"}
local capsuleFields={"vertical","radius","span"}
local function copyRow(source,fields)
    assert(readable(source) and type(source)=="table")
    local result={}
    for _,field in ipairs(fields) do
        local value=source[field]
        assert(readable(value) and (value==nil or A.finite(value)
            or field=="face" and type(value)=="string" or field=="vertical" and type(value)=="boolean"))
        result[field]=value
    end
    return result
end
local function copyRows(source,fields)
    assert(readable(source) and type(source)=="table")
    local result={}
    for i,row in ipairs(source) do result[i]=copyRow(row,fields) end
    return result
end
local function resolveDescription(source)
    if not source then return end
    local g={anchor=source.anchor,owner=source.owner,provider=source.provider,
        segments=copyRows(source.segments,segmentFields),blocks=copyRows(source.blocks,boxFields)}
    for _,field in ipairs({"uiShape","innerRadius","rotating","portraitRim","unsafe"}) do
        local value=source[field]
        assert(readable(value) and (value==nil or type(value)=="boolean" or type(value)=="string" or A.finite(value)))
        g[field]=value
    end
    for _,shape in ipairs({{"disks",diskFields},{"mapLips",boxFields}}) do
        local value=source[shape[1]]
        assert(readable(value))
        if value then g[shape[1]]=copyRows(value,shape[2]) end
    end
    assert(readable(source.rim) and readable(source.capsule))
    if source.rim then g.rim=copyRow(source.rim,boxFields) end
    if source.capsule then g.capsule=copyRow(source.capsule,capsuleFields) end
    return g
end

local function resolve(key,host,art,arcs,ui,standby)
    local g
    if standby then g=A.targetStandbyEdges()
    elseif ui[key] then g=resolveDescription(ui[key].geometry)
    elseif key=="minimap" then if art then g=mapLayout(host,art,arcs) end
    elseif key=="tracker" then if art then g=headerLayout(host,art) end
    elseif A.actionBarNames[key] then g=A.actionEdges(nil,key)
    elseif A.actionCaps[key] then g=A.actionCapEdges(key)
    elseif key=="xp" then g=A.experienceEdges()
    elseif key=="player" or key=="target" then g=A.unitEdges(key) end
    if not g or not standby and (not A.edgeVisible(g.anchor) or not A.edgeVisible(g.owner)) then return end
    if g.provider and not A.edgeBox(g.anchor,g.anchor) then return end
    if key~="minimap" then block(g,MinimapBackdrop,2) end
    if key~="tracker" then trackerContents(g) end
    if key~="player" then block(g,PlayerFrame,2) end
    if key~="target" then block(g,TargetFrame,2) end
    if key~="actionbar" then block(g,MainActionBar,2) end
    block(g,BuffFrame,2); block(g,DebuffFrame,2); block(g,PlayerCastingBarFrame,2)
    block(g,TalkingHeadFrame,2); block(g,BossBanner,2)
    for _,other in ipairs(A.edgeKeys) do
        if other~=key and ui[other] then
            for _,anchor in ipairs(ui[other].obstacles) do
                if anchor~=g.anchor and anchor~=g.owner then block(g,anchor,2) end
            end
        end
    end
    if g.unsafe or #g.segments==0 then return end
    g.anchorAtlas=A.edgeAtlas(g.anchor)
    local anchorScale,parentScale=g.anchor:GetEffectiveScale(),UIParent:GetEffectiveScale()
    if not (A.finite(anchorScale) and anchorScale>0 and A.finite(parentScale) and parentScale>0) then return end
    g.scale=anchorScale/parentScale
    g.width,g.height=g.anchor:GetSize()
    if not (A.finite(g.scale) and g.scale>0 and A.finite(g.width) and g.width>0 and A.finite(g.height) and g.height>0) then return end
    local x,y=g.anchor:GetCenter()
    if not (A.finite(x) and A.finite(y)) then return end
    g.screenX,g.screenY=x*g.scale,y*g.scale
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
    if A.actionBarNames[key] and (not g.uiShape or g.uiShape=="segments") then
        g.groups.snow=A.actionSnowGroup(g)
    end
    if #g.groups.all>0 then return g end
end
function A.resolveEdges(key,host,art,arcs,ui,standby)
    local ok,g=pcall(resolve,key,host,art,arcs,ui or A.inspectUI(),standby)
    if ok then return g end
end

local function equalRow(a,b,fields)
    if not a or not b then return a==b end
    for _,k in ipairs(fields) do
        local x,y=a[k],b[k]
        if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then return false end
        if x~=y and (not A.finite(x) or not A.finite(y) or abs(x-y)>.025) then return false end
    end
    return true
end
local function equalList(a,b,fields)
    if not a or not b then return a==b end
    if #a~=#b then return false end
    for i,row in ipairs(a) do
        if not equalRow(row,b[i],fields) then return false end
    end
    return true
end
local function equalGuard(a,b)
    if not a or not b then return a==b end
    if #a~=#b then return false end
    for i,entry in ipairs(a) do
        if entry.object~=b[i].object or entry.pad~=b[i].pad then return false end
    end
    return true
end
function A.sameEdges(a,b)
    return a and b and a.anchor==b.anchor and a.owner==b.owner and a.anchorAtlas==b.anchorAtlas
        and a.provider==b.provider and a.uiShape==b.uiShape and a.innerRadius==b.innerRadius
        and a.rotating==b.rotating and a.scale==b.scale and a.width==b.width and a.height==b.height
        and a.standby==b.standby and a.portraitRim==b.portraitRim
        and a.movingObstacles==b.movingObstacles and equalGuard(a.trackerGuard,b.trackerGuard)
        and a.screenX==b.screenX and a.screenY==b.screenY
        and equalList(a.segments,b.segments,segmentFields) and equalList(a.blocks,b.blocks,boxFields)
        and equalList(a.disks,b.disks,diskFields) and equalList(a.mapLips,b.mapLips,boxFields)
        and equalRow(a.rim,b.rim,boxFields) and equalRow(a.capsule,b.capsule,capsuleFields)
end

-- Sample a position by length, keeping the complete sprite inside the segment's
-- ends. The normal points into the free space. Tangency keeps the map disk clear.
function A.edgePoint(g,face,position,width,slide)
    local group=g.groups[face]
    if not group or #group==0 then return end
    local at=min(.999999,max(0,position))*group.length
    for i,seg in ipairs(group) do
        if at<=seg.len or i==#group then
            if slide then at=max(0,min(seg.len,at+slide)) end
            width=min(width,seg.len*.95)
            local u=(width*.5+max(0,seg.len-width)*min(1,at/seg.len))/seg.len
            if seg.r then
                local a=seg.a+(seg.b-seg.a)*u
                local nx,ny=math.cos(a),math.sin(a)
                return seg.cx+seg.r*nx,seg.cy+seg.r*ny,nx,ny,width
            end
            return seg.x1+(seg.x2-seg.x1)*u,seg.y1+(seg.y2-seg.y1)*u,seg.nx,seg.ny,width,seg.room
        end
        at=at-seg.len
    end
end

-- Separating axes for an oriented sprite against every protected rectangle.
-- Testing the full quad also protects antialiased edge pixels and highlights.
function A.edgeClear(g,cx,cy,nx,ny,hw,hh)
    if g.disks then
        for _,d in ipairs(g.disks) do
            local x,y=cx-d.x,cy-d.y
            local u=max(0,abs(x*ny-y*nx)-hw)
            local v=max(0,abs(x*nx+y*ny)-hh)
            if u*u+v*v<d.r*d.r then return false end
        end
    end
    if g.innerRadius then
        -- Closest point of the rotated sprite to the center of the map.
        local u=max(0,abs(cx*ny-cy*nx)-hw)
        local v=max(0,abs(cx*nx+cy*ny)-hh)
        if u*u+v*v<g.innerRadius*g.innerRadius then return false end
    end
    local dx=abs(ny)*hw+abs(nx)*hh
    local dy=abs(nx)*hw+abs(ny)*hh
    local left,right,bottom,top=cx-dx,cx+dx,cy-dy,cy+dy
    for _,b in ipairs(g.blocks) do
        if right>b.left and left<b.right and top>b.bottom and bottom<b.top then
            local ex,ey=(b.right-b.left)*.5,(b.top-b.bottom)*.5
            local x,y=cx-(b.left+b.right)*.5,cy-(b.top+b.bottom)*.5
            if abs(x*ny-y*nx)<hw+ex*abs(ny)+ey*abs(nx)
                and abs(x*nx+y*ny)<hh+ex*abs(nx)+ey*abs(ny) then return false end
        end
    end
    return true
end
