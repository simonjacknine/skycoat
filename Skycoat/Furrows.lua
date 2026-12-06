local _, A = ...
local min,max,abs,floor=math.min,math.max,math.abs,math.floor
local bins=16
A.furrowBins=bins

-- Cuts are missing dry grains; piles are real grains still included in drift.
-- In a column the loose mass is the undisturbed load minus its cut. The
-- sum of the columns and endpoint piles is exactly the stationary dry stock.
local function dry(c)
    return max(0,c.drift-c.sandToe-c.slipMass-c.sandWet[1]-c.sandWet[2])
end
local function newFurrow()
    local f={cuts={},piles={},peaks={}}
    for i=1,bins do f.cuts[i],f.piles[i],f.peaks[i]=0,0,(i-.5)/bins end
    return f
end
function A.scaleFurrow(f,retain)
    for i=1,bins do
        f.cuts[i]=f.cuts[i]*retain
        f.piles[i]=f.piles[i]*retain
    end
end
local function totals(f)
    local cut,piled,deepest=0,0,0
    for i=1,bins do
        cut,piled,deepest=cut+f.cuts[i],piled+f.piles[i],max(deepest,f.cuts[i])
    end
    return cut,piled,deepest
end
function A.furrowColumn(c)
    local cut,piled=totals(c.furrow)
    return max(.000001,(dry(c)-piled+cut)/bins)
end
function A.fitFurrow(c)
    local f=c.furrow
    local stock=dry(c)
    local cut,piled,deepest=totals(f)
    -- Wetting or an avalanche can reduce the stock between two strokes.
    -- Even the deepest column then needs a nonnegative remaining load.
    local needed=piled+max(0,bins*deepest-cut)
    if stock<.000002 or cut+piled<.000005 then c.furrow=nil; return end
    if needed>stock then
        local keep=stock/needed
        A.scaleFurrow(f,keep)
        cut,piled=cut*keep,piled*keep
    end
    return (stock-piled+cut)/bins
end
function A.copyFurrow(f)
    local v={at=f.at,tx=f.tx,ty=f.ty,cuts={},piles={},peaks={}}
    for i=1,bins do v.cuts[i],v.piles[i],v.peaks[i]=f.cuts[i],f.piles[i],f.peaks[i] end
    return v
end
local function bounded(v,lo,hi) return A.finite(v) and v>=lo and v<=hi end
function A.loadFurrow(c,v)
    if type(v)~="table" or type(v.cuts)~="table" or type(v.piles)~="table"
        or type(v.peaks)~="table" or not bounded(v.at,-2,3)
        or not bounded(v.tx,-1,1) or not bounded(v.ty,-1,1)
        or abs(v.tx*v.tx+v.ty*v.ty-1)>.001 then return end
    local f=newFurrow()
    f.at,f.tx,f.ty=v.at,v.tx,v.ty
    for i=1,bins do
        if bounded(v.cuts[i],0,1) then f.cuts[i]=v.cuts[i] end
        local peak=v.peaks[i]
        if bounded(peak,-2,3) and bounded(v.piles[i],0,1) then f.peaks[i],f.piles[i]=peak,v.piles[i] end
    end
    c.furrow=f
    A.fitFurrow(c)
end

-- Map the touched paint onto the tangent of the same ledge. The angle,
-- rather than a screen-X offset, locates a pile on a curved portrait/bezel.
function A.sandAlong(base,x,y)
    local tx,ty=base.ny,-base.nx
    local d
    if base.radius then
        local dx,dy=x-base.cx,y-base.cy
        d=base.radius*math.atan2(dx*tx+dy*ty,dx*base.nx+dy*base.ny)
    else
        d=(x-base.x)*tx+(y-base.y)*ty
    end
    return min(3,max(-2,.5+d/base.w))
end
-- Set an endpoint pile on the exposed contour. The original toe touches a
-- round bezel on a tangent and can support its outer grains up to two units
-- above the local arc. A protected portrait or marker may occupy the arc.
function A.bermPose(edge,base,at,w,h)
    local d=(at-.5)*base.w
    local nx,ny=base.nx,base.ny
    local x,y=base.x-nx*base.h*.5+ny*d,base.y-ny*base.h*.5-nx*d
    local shelf=0
    if not base.radius then
        local rim=edge.geom.rim
        if d*base.side+w*.5>base.length or rim and (x-(rim.left+rim.right)*.5)*base.side<w*.5 then return end
    end
    if base.radius then
        local co,si=math.cos(d/base.radius),math.sin(d/base.radius)
        nx,ny=nx*co+ny*si,ny*co-nx*si
        x,y=base.cx+base.radius*nx,base.cy+base.radius*ny
        local seg=base.sector
        if seg then
            local angle=math.atan2(ny,nx)%(2*math.pi)
            local spread=math.atan(w*.5/base.radius)
            if angle-spread<seg.a or angle+spread>seg.b then return end
        end
        shelf=min(2.1,base.radius*(1/max(.1,co)-1)+.4+.5*w*abs(si)/max(.1,co))
    end
    for level=1,(shelf>.01 and 2 or 1) do
        local lift=h*.5+(level==1 and 0 or shelf)
        local xx,yy=x+nx*lift,y+ny*lift
        if edge:clearQuad(xx,yy,nx,ny,w,h) then return xx,yy,nx,ny end
    end
end
local function contactEnd(stroke,base,enter,leave)
    if stroke.last and leave<=stroke.last then return end
    -- Start at the last actual painted cell. If its curved foot is hidden
    -- by native chrome, walk back over that same painted interval to the
    -- nearest place that can support the mound.
    local steps=max(1,math.ceil((leave-enter)*stroke.length))
    for n=0,steps do
        local t=leave-(leave-enter)*n/steps
        if stroke.last and t<=stroke.last then break end
        local at=A.sandAlong(base,stroke.x+stroke.dx*t,stroke.y+stroke.dy*t)
        if A.bermPose(stroke.edge,base,at,2.4,2) then
            stroke.last,stroke.at=t,at
            break
        end
    end
end
local function bin(u) return max(1,min(bins,1+floor(u*bins))) end
function A.sandContact(stroke,q,enter,leave)
    local base=q.sandBase
    local a=A.sandAlong(base,stroke.x+stroke.dx*enter,stroke.y+stroke.dy*enter)
    local b=A.sandAlong(base,stroke.x+stroke.dx*leave,stroke.y+stroke.dy*leave)
    contactEnd(stroke,base,enter,leave)
    if q.sandPile then stroke.grab[q.sandPile]=true; return end
    if q.sandShare then stroke[q.sandShare]=true; return end
    local pad=1.65/base.w
    local lo,hi=min(a,b)-pad,max(a,b)+pad
    for i=bin(lo),bin(hi) do
        local covered=max(0,min(i/bins,hi)-max((i-1)/bins,lo))*bins
        stroke.ink[i]=max(stroke.ink[i] or 0,min(1,covered))
    end
end
function A.carveFurrow(c,stroke,force)
    if not stroke.last then return end
    local f=c.furrow
    local column=f and A.fitFurrow(c) or dry(c)/bins
    f=c.furrow or newFurrow()
    local amount,carried=0,0
    for i=1,bins do
        if stroke.ink[i] then
            local taken=max(0,column-f.cuts[i])*force*stroke.ink[i]
            f.cuts[i]=f.cuts[i]+taken
            amount=amount+taken
        end
        if stroke.grab[i] then
            carried=carried+f.piles[i]
            f.piles[i]=0
        end
    end
    if stroke.sandToe then
        local taken=c.sandToe*force
        amount=amount+taken; c.sandToe=c.sandToe-taken
    end
    if stroke.slipMass then
        local taken=c.slipMass*force
        amount=amount+taken; c.slipMass=c.slipMass-taken
        if c.slipMass==0 then c.slipP=1 end
    end
    if amount+carried<=.0000001 then return end
    local i=bin(stroke.at)
    f.at,f.peaks[i]=stroke.at,stroke.at
    f.tx,f.ty=stroke.base.ny,-stroke.base.nx
    f.piles[i]=f.piles[i]+amount+carried
    c.furrow=f
    return amount+carried
end

function A.refillFurrow(c,incoming,flyingShare,step)
    local f=c.furrow
    local ground=incoming*(1-flyingShare)
    if ground>0 then
        -- Still ground deposition follows the existing relief. Only grains
        -- actually transported by wind advance a front across the groove.
        local old=dry(c)-incoming
        if old>.000001 then A.scaleFurrow(f,1+ground/old) end
    end
    if not step.sandMoving then return incoming end
    local retain=math.exp(-.64*step.flyingGrains*step.dt)
    local swept=0
    for i=1,bins do
        local old=f.piles[i]
        f.piles[i]=old*retain
        swept=swept+old-f.piles[i]
    end
    local fresh=.21*incoming*flyingShare
    local available=swept+fresh
    local forward=step.sandSide*f.tx-.25*f.ty>=0
    for n=1,bins do
        if available<=0 then break end
        local i=forward and n or bins+1-n
        local filled=min(f.cuts[i],available)
        f.cuts[i],available=f.cuts[i]-filled,available-filled
    end
    -- Captured grains allocated to a groove cannot also load the slip face.
    return incoming-max(0,fresh-available)
end
