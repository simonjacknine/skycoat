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
function A.edgeBox(obj,anchor,pad,ax,ay,as,out)
    if not frame(obj) or not frame(anchor) or blockedFrame(obj) or blockedFrame(anchor) or not obj.GetRect then return end
    local x,y,w,h=obj:GetRect()
    if not readable(as) then return end
    if as==nil then ax,ay=anchor:GetCenter(); as=anchor:GetEffectiveScale() end
    local os=obj:GetEffectiveScale()
    if not (A.finite(x) and A.finite(y) and A.finite(w) and A.finite(h) and A.finite(ax) and A.finite(ay)
        and A.finite(os) and A.finite(as) and as>0 and os>0 and w>=0 and h>=0) then return end
    local k=os/as
    pad=pad or 0
    out=out or {}
    out.left,out.bottom,out.right,out.top=x*k-ax-pad,y*k-ay-pad,(x+w)*k-ax+pad,(y+h)*k-ay+pad
    return out
end

-- Each caller keeps its own native snapshot while another slot can inspect a
-- changed layout. Public queries without a slot still return independent data.
-- Effect callbacks only see the geometry; neither side of this lookup owns a slot.
local nativeScratch=setmetatable({},{__mode="kv"})
function A.newEdgeScratch()
    local scratch={boxes={},arcs={},lines={},obstacles={},lips={},upper={},lower={}}
    scratch.geometry={segments={},blocks={},groups={top={},bottom={},side={},all={}}}
    nativeScratch[scratch.geometry]=scratch
    return scratch
end
local function clearList(list)
    for i=#list,1,-1 do list[i]=nil end
end
local function pooled(pool,index)
    if not pool then return {} end
    local row=pool[index]
    if not row then row={}; pool[index]=row end
    return row
end
local nativeFields={"unsafe","rotating",
    "portraitRim","disks","standby","covered","container","uiShape","rim","capsule","innerRadius",
    "mapLips","obstacles","upperBlocks","lowerBlocks"}
function A.nativeEdgeGeometry(host,anchor,scratch,ax,ay,scale,w,h)
    if not scratch then return {owner=host,anchor=anchor,segments={},blocks={}} end
    if not frame(host) or blockedFrame(host) or not frame(anchor) or blockedFrame(anchor) then return end
    if not readable(scale) then return end
    if scale==nil then
        ax,ay=anchor:GetCenter()
        scale=anchor:GetEffectiveScale()
        w,h=anchor:GetSize()
    end
    if not (A.finite(ax) and A.finite(ay) and A.finite(scale) and scale>0
        and A.finite(w) and w>0 and A.finite(h) and h>0) then return end
    local g=scratch.geometry
    scratch.ax,scratch.ay,scratch.scale=ax,ay,scale
    g.owner,g.anchor,g.width,g.height=host,anchor,w,h
    clearList(scratch.obstacles)
    clearList(scratch.lips)
    clearList(scratch.upper)
    clearList(scratch.lower)
    clearList(g.segments)
    clearList(g.blocks)
    if g.groups.snow then g.groups.snow=nil end
    for _,group in pairs(g.groups) do
        if group[1] then
            clearList(group)
            group.length=nil
            if group.lastPosition~=nil then group.lastPosition=nil end
            if group.lastSegment then group.lastSegment,group.lastDistance=nil,nil end
        end
    end
    for i=1,#nativeFields do
        local field=nativeFields[i]
        if g[field]~=nil then g[field]=nil end
    end
    return g
end
local function anchorSize(g)
    if nativeScratch[g] then return g.width,g.height end
    return g.anchor:GetSize()
end
local function horizontal(g,left,right,y,ny,face)
    local i=#g.segments+1
    local scratch=nativeScratch[g]
    local s=pooled(scratch and scratch.lines,i)
    s.x1,s.y1,s.x2,s.y2,s.nx,s.ny,s.face=left,y,right,y,0,ny,face
    g.segments[i]=s
end
local function block(geom,obj,pad)
    if not readable(obj) then geom.unsafe=true; return end
    if not obj then return end
    if not frame(obj) or blockedFrame(obj) then geom.unsafe=true; return end
    local scratch=nativeScratch[geom]
    local shown=obj:IsVisible()
    if issecretvalue and issecretvalue(shown) then geom.unsafe=true; return end
    if not shown then return end
    local alpha=obj.GetEffectiveAlpha and obj:GetEffectiveAlpha() or obj:GetAlpha()
    if not A.finite(alpha) then geom.unsafe=true; return end
    if alpha<=.002 then return end
    local b
    if scratch then
        b=A.edgeBox(obj,geom.anchor,pad,scratch.ax,scratch.ay,scratch.scale,pooled(scratch.boxes,#geom.blocks+1))
    else
        b=A.edgeBox(obj,geom.anchor,pad)
    end
    if not b then geom.unsafe=true; return end
    local w,h=anchorSize(geom)
    if not (A.finite(w) and A.finite(h)) then geom.unsafe=true; return end
    -- Far-away known HUD modules need no per-sprite collision checks.
    if geom.disks and not geom.portraitRim or b.left<w*.5+44 and b.right>-w*.5-44 and b.bottom<h*.5+44 and b.top>-h*.5-A.iceFallDepth-4 then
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
    local w,h=anchorSize(g)
    if b.left < -w/2 or b.right > w/2 or b.bottom < -h/2 or b.top > h/2 then
        local scratch=nativeScratch[g]
        g.obstacles=g.obstacles or scratch and scratch.obstacles or {}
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
    local aw,ah=anchorSize(g)
    local round=g.rotating or g.uiShape=="round" or not g.uiShape
    local dx,dy=2*x/aw,2*y/ah
    if round then
        local squared=dx*dx+dy*dy
        if squared<.73*.73 or squared>1.22*1.22 then return end
    else
        local d=max(abs(dx),abs(dy))
        if d<.73 or d>1.22 then return end
    end
    local half=w*.23
    if y>=-h*.5 then horizontal(g,x-half,x+half,box.top+.05,1,"top") end
    if y<=h*.5 then
        horizontal(g,x-half,x+half,box.bottom-.05,-1,"bottom")
        local scratch=nativeScratch[g]
        g.mapLips=g.mapLips or scratch and scratch.lips or {}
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
local mapArcs={{math.rad(14),math.rad(75),"top",1},{math.rad(105),math.rad(161),"top",2},
    {math.rad(201),math.rad(256),"bottom",4},{math.rad(280),math.rad(293),"bottom",8}}
local function mapLayout(host,anchor,arcs,scratch)
    local g=A.nativeEdgeGeometry(host,anchor,scratch)
    if not g then return end
    g.rotating=anchor==MinimapCompassTextureUnderlay
    local radius,cy=A.mapRim(anchorSize(g))
    for _,arc in ipairs(mapArcs) do
        if math.floor(arcs/arc[4])%2==1 then
            local i=#g.segments+1
            local s=pooled(scratch and scratch.arcs,i)
            s.cx,s.cy,s.r,s.a,s.b,s.face=0,cy,radius,arc[1],arc[2],arc[3]
            g.segments[i]=s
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
local function adjacent(g,host,...)
    for i=1,select("#",...) do
        local child=select(i,...)
        if child~=host and not A.ownedFrames[child] and child.Header then
            block(g,child.Header,1); block(g,child.ContentsFrame,1)
        end
    end
end
local function headerLayout(host,anchor,scratch)
    local g=A.nativeEdgeGeometry(host,anchor,scratch)
    if not g then return end
    local w,h=anchorSize(g)
    horizontal(g,-.425*w,.265*w,.35*h,1,"top")
    horizontal(g,-.425*w,.265*w,-.35*h,-1,"bottom")
    block(g,host.Text,1); block(g,host.MinimizeButton,2); block(g,host.FilterButton,2)
    -- Expanded sections below All Objectives may occupy the lower ledge.
    local container=host:GetParent()
    if A.edgeVisible(container) and container.GetChildren then
        adjacent(g,host,container:GetChildren())
    end
    return g
end

local function trackerModules(g,...)
    for i=1,select("#",...) do
        local module=select(i,...)
        if A.edgeVisible(module) and module.Header then
            block(g,module.Header,2)
            block(g,module.ContentsFrame,2)
        end
    end
end
local function trackerContents(g)
    local container=ObjectiveTrackerFrame
    if not A.edgeVisible(container) then return end
    block(g,container.Header,2)
    -- The tracker can own a tall, mostly empty layout rectangle. Its visible
    -- headers and actual content frames are the areas occupied by quest text.
    trackerModules(g,container:GetChildren())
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
    if fields==segmentFields then
        assert(result.face=="top" or result.face=="side" or result.face=="bottom")
        if result.r then
            assert(result.r>0 and result.cx and result.cy and result.a and result.b and result.b>result.a)
        else
            assert(result.x1 and result.x2 and result.y1 and result.y2 and result.nx and result.ny)
            assert(abs(result.nx^2+result.ny^2-1)<.001)
            local dx,dy=result.x2-result.x1,result.y2-result.y1
            local length=math.sqrt(dx*dx+dy*dy)
            assert(A.finite(length) and length>0 and abs(dx*result.nx+dy*result.ny)<=.001*length)
        end
    elseif fields==boxFields then
        assert(result.left and result.right and result.left<=result.right
            and result.bottom and result.top and result.bottom<=result.top)
    elseif fields==diskFields then
        assert(result.x and result.y and result.r and result.r>0)
    elseif fields==capsuleFields then
        assert(type(result.vertical)=="boolean" and result.span and result.span>=0 and result.radius and result.radius>0)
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
    if g.uiShape=="round" or g.rotating then assert(g.segments[1] and g.segments[1].r) end
    assert(g.innerRadius==nil or A.finite(g.innerRadius) and g.innerRadius>=0)
    return g
end

local function higherTop(a,b) return a.top>b.top end
local function lowerBottom(a,b) return a.bottom<b.bottom end
local function orderBlocks(g)
    if #g.blocks<2 then return end
    local scratch=nativeScratch[g]
    local upper,lower=scratch and scratch.upper or {},scratch and scratch.lower or {}
    for i,b in ipairs(g.blocks) do
        upper[i],lower[i]=b,b
    end
    table.sort(upper,higherTop)
    table.sort(lower,lowerBottom)
    upper.source=g.blocks
    g.upperBlocks,g.lowerBlocks=upper,lower
end

local function resolve(key,host,art,arcs,ui,standby,scratch)
    local g
    if standby then g=A.targetStandbyEdges()
    elseif ui[key] then g=resolveDescription(ui[key].geometry)
    elseif key=="minimap" then if art then g=mapLayout(host,art,arcs,scratch) end
    elseif key=="tracker" then if art then g=headerLayout(host,art,scratch) end
    elseif A.actionBarNames[key] then g=A.actionEdges(nil,key,scratch)
    elseif A.actionCaps[key] then g=A.actionCapEdges(key,scratch)
    elseif key=="xp" then g=A.experienceEdges(scratch)
    elseif key=="player" or key=="target" then g=A.unitEdges(key,scratch) end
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
    scratch=nativeScratch[g]
    local anchorScale=scratch and scratch.scale or g.anchor:GetEffectiveScale()
    local parentScale=UIParent:GetEffectiveScale()
    if not (A.finite(anchorScale) and anchorScale>0 and A.finite(parentScale) and parentScale>0) then return end
    g.scale=anchorScale/parentScale
    g.width,g.height=anchorSize(g)
    if not (A.finite(g.scale) and g.scale>0 and A.finite(g.width) and g.width>0 and A.finite(g.height) and g.height>0) then return end
    local x,y
    if scratch then x,y=scratch.ax,scratch.ay else x,y=g.anchor:GetCenter() end
    if not (A.finite(x) and A.finite(y)) then return end
    g.screenX,g.screenY=x*g.scale,y*g.scale
    if not scratch then g.groups={top={},bottom={},side={},all={}} end
    for _,seg in ipairs(g.segments) do
        local dx,dy,len
        if seg.r then len=(seg.b-seg.a)*seg.r
        else
            dx,dy=seg.x2-seg.x1,seg.y2-seg.y1
            len=math.sqrt(dx*dx+dy*dy)
        end
        if len>1 then
            local invLen=1/len
            seg.len,seg.invLen=len,invLen
            if dx then
                seg.dx,seg.dy,seg.tx,seg.ty=dx,dy,dx*invLen,dy*invLen
            else
                seg.angleRate=(seg.b-seg.a)*invLen
            end
            local group,all=g.groups[seg.face],g.groups.all
            group[#group+1],all[#all+1]=seg,seg
            group.length,all.length=(group.length or 0)+len,(all.length or 0)+len
        elseif scratch then
            seg.len,seg.invLen,seg.tx,seg.ty,seg.dx,seg.dy,seg.angleRate=nil,nil,nil,nil,nil,nil,nil
        end
    end
    if A.actionBarNames[key] and (not g.uiShape or g.uiShape=="segments") then
        g.groups.snow=A.actionSnowGroup(g,scratch)
    end
    orderBlocks(g)
    for _,group in pairs(g.groups) do
        if #group>1 then group.lastPosition=false end
    end
    if #g.groups.all>0 then return g end
end
function A.resolveEdges(key,host,art,arcs,ui,standby,scratch)
    ui=ui or A.inspectUI()
    if scratch and scratch.busy then scratch=nil end
    if scratch then scratch.busy=true end
    local ok,g=pcall(resolve,key,host,art,arcs,ui,standby,scratch)
    if scratch then scratch.busy=false end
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
function A.sameEdges(a,b)
    return a and b and a.anchor==b.anchor and a.owner==b.owner and a.anchorAtlas==b.anchorAtlas
        and a.provider==b.provider and a.uiShape==b.uiShape and a.innerRadius==b.innerRadius
        and a.rotating==b.rotating and a.scale==b.scale and a.width==b.width and a.height==b.height
        and a.standby==b.standby and a.portraitRim==b.portraitRim
        and a.screenX==b.screenX and a.screenY==b.screenY
        and equalList(a.segments,b.segments,segmentFields) and equalList(a.blocks,b.blocks,boxFields)
        and equalList(a.disks,b.disks,diskFields) and equalList(a.mapLips,b.mapLips,boxFields)
        and equalRow(a.rim,b.rim,boxFields) and equalRow(a.capsule,b.capsule,capsuleFields)
end

-- Sample a position by length, keeping the complete sprite inside the segment's
-- ends. The normal points into the free space. Tangency keeps the map disk clear.
function A.edgePoint(g,face,position,width,slide,seam)
    local group=g.groups[face]
    local seg=group and group[1]
    if not seg then return end
    local at
    if group.lastPosition==position then
        seg,at=group.lastSegment,group.lastDistance
    else
        local p=position
        if not (p>=0) then p=0 elseif p>.999999 then p=.999999 end
        at=p*group.length
        if at>seg.len then
            for i=2,#group do
                at=at-seg.len
                seg=group[i]
                if not seg then return end
                if at<=seg.len then break end
            end
        end
        -- Shading and drawing sample the same station with different widths.
        -- Only resolved multi-segment groups retain the last lookup.
        if group.lastPosition~=nil then
            group.lastPosition,group.lastSegment,group.lastDistance=position,seg,at
        end
    end
    local len=seg.len
    if slide then at=max(0,min(len,at+slide)) elseif at>len then at=len end
    if width>len*.95 then width=len*.95 end
    local invLen=seg.invLen or 1/len
    -- A seated sprite can straddle the decorative seam by a subpixel.
    -- Its actual vertices still pass the full protected-content check.
    local inset=width*.5
    if seam then inset=max(0,inset-seam) end
    local along=inset+(len-2*inset)*(at*invLen)
    if seg.r then
        local a=seg.a+(seg.angleRate or (seg.b-seg.a)*invLen)*along
        local nx,ny=math.cos(a),math.sin(a)
        return seg.cx+seg.r*nx,seg.cy+seg.r*ny,nx,ny,width
    end
    local tx,ty=seg.tx or (seg.x2-seg.x1)*invLen,seg.ty or (seg.y2-seg.y1)*invLen
    return seg.x1+tx*along,seg.y1+ty*along,seg.nx,seg.ny,width,seg.room
end

-- Keep the centered comparison even for a world-aligned quad. Adding
-- half-widths to decimal edges can round differently at tangency.
local function touchesBlock(left,right,bottom,top,cx,cy,nx,ny,hw,hh,ax,ay,dx,dy)
    local ex,ey=(right-left)*.5,(top-bottom)*.5
    local x,y=cx-(left+right)*.5,cy-(bottom+top)*.5
    if not ax then return abs(x)<dx+ex and abs(y)<dy+ey end
    return abs(x*ny-y*nx)<hw+ex*ay+ey*ax and abs(x*nx+y*ny)<hh+ex*ax+ey*ay
end

-- Separating axes for an oriented sprite against every protected rectangle.
-- Testing the full quad also protects antialiased edge pixels and highlights.
function A.edgeClear(g,cx,cy,nx,ny,hw,hh,maskedRim)
    local blocks,disks=g.blocks,g.disks
    if disks then
        for i=1,#disks do
            local d=disks[i]
            if not d then break end
            local x,y=cx-d.x,cy-d.y
            local u=abs(x*ny-y*nx)-hw
            local radius=abs(d.r)
            -- The native 60-unit player portrait sits BEHIND the gilt. Only
            -- its atlas-masked foreground can use these two units of metal.
            if maskedRim and g.portraitRim and i==1 then radius=radius-2 end
            if u<radius then
                local v=abs(x*nx+y*ny)-hh
                if v<radius then
                    if u<0 then u=0 end
                    if v<0 then v=0 end
                    if u*u+v*v<radius*radius then return false end
                end
            end
        end
    end
    local inner=g.innerRadius
    if inner then
        -- Closest point of the rotated sprite to the center of the map.
        local u=max(0,abs(cx*ny-cy*nx)-hw)
        local v=max(0,abs(cx*nx+cy*ny)-hh)
        if u*u+v*v<inner*inner then return false end
    end
    if not blocks[1] then return true end
    local ax,ay,dx,dy
    if nx==0 and (ny==1 or ny==-1) then
        dx,dy=hw,hh
    elseif ny==0 and (nx==1 or nx==-1) then
        dx,dy=hh,hw
    else
        ax,ay=abs(nx),abs(ny)
        dy=ax*hw+ay*hh
    end
    local bottom,top=cy-dy,cy+dy
    local upper=g.upperBlocks
    local count=#blocks
    if upper and upper.source==blocks and #upper==count then
        -- Start from the outermost obstacle on this side. The ordering makes
        -- one of the vertical comparisons double as the end of the scan.
        if cy>=0 then
            if upper[1].top<=bottom then return true end
            if not dx then dx=ay*hw+ax*hh end
            local left,right=cx-dx,cx+dx
            for i=1,count do
                local b=upper[i]
                local blockTop=b.top
                if blockTop<=bottom then break end
                local blockLeft,blockRight,blockBottom=b.left,b.right,b.bottom
                if blockBottom<top and blockLeft<right and blockRight>left
                    and touchesBlock(blockLeft,blockRight,blockBottom,blockTop,cx,cy,nx,ny,hw,hh,ax,ay,dx,dy) then return false end
            end
        else
            local lower=g.lowerBlocks
            if lower[1].bottom>=top then return true end
            if not dx then dx=ay*hw+ax*hh end
            local left,right=cx-dx,cx+dx
            for i=1,count do
                local b=lower[i]
                local blockBottom=b.bottom
                if blockBottom>=top then break end
                local blockLeft,blockRight,blockTop=b.left,b.right,b.top
                if blockTop>bottom and blockLeft<right and blockRight>left
                    and touchesBlock(blockLeft,blockRight,blockBottom,blockTop,cx,cy,nx,ny,hw,hh,ax,ay,dx,dy) then return false end
            end
        end
    else
        if not dx then dx=ay*hw+ax*hh end
        local left,right=cx-dx,cx+dx
        for i=1,count do
            local b=blocks[i]
            if not b then break end
            local blockLeft,blockRight=b.left,b.right
            if blockLeft<right and blockRight>left then
                local blockBottom,blockTop=b.bottom,b.top
                if blockBottom<top and blockTop>bottom
                    and touchesBlock(blockLeft,blockRight,blockBottom,blockTop,cx,cy,nx,ny,hw,hh,ax,ay,dx,dy) then return false end
            end
        end
    end
    return true
end
