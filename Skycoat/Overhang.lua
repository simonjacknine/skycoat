local addonName, A = ...
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local abs,min,max=math.abs,math.min,math.max
local pi,sin,cos,sqrt=math.pi,math.sin,math.cos,math.sqrt
local Overhang={}
Overhang.__index=Overhang
A.Overhang=Overhang
A.maxOverhang=22

function A.newOverhang(key)
    return setmetatable({key=key,salt=A.moduleSalts[key],pool={},pass=0},Overhang)
end
function Overhang:hide()
    if self.active then self:clearBrush() end
    self.drawnState=nil
    if self.frame and self.frame:IsShown() then self.frame:Hide() end
    if self.contactFrame and self.contactFrame:IsShown() then self.contactFrame:Hide() end
    self.compassDirty=nil
    self.active=false
end

local function sectionBounds(g)
    if g.uiShape~="round" and g.uiShape~="segments" then return end
    local bounds={}
    for _,s in ipairs(g.segments) do
        if s.r then
            bounds[#bounds+1]={cx=s.cx,cy=s.cy,r=s.r,
                inner2=max(0,(g.capsule and s.r or s.r-1)-.001)^2,
                outer2=(s.r+A.maxOverhang+.001)^2,
                ax=-sin(s.a),ay=cos(s.a),bx=sin(s.b),by=-cos(s.b)}
        elseif s.len then
            bounds[#bounds+1]={cx=(s.x1+s.x2)*.5,cy=(s.y1+s.y2)*.5,
                nx=s.nx,ny=s.ny,half=s.len*.5}
        end
    end
    return bounds
end
function Overhang:bind(g)
    if not g then self:hide(); return false end
    if not self.frame then
        local f=CreateFrame("Frame",nil,UIParent)
        f:Hide(); f:EnableMouse(false); f:EnableMouseWheel(false)
        f:SetFrameStrata("BACKGROUND"); f:SetFrameLevel(1)
        self.frame=f; A.ownedFrames[f]=true
    end
    local old=self.geom
    local changed=not self.active or not A.sameEdges(old,g)
    if changed then
        self:clearBrush()
        self.drawnState=nil
        if not old or old.scale~=g.scale then self.frame:SetScale(g.scale) end
        if not old or old.anchor~=g.anchor then
            self.frame:ClearAllPoints()
            self.frame:SetAllPoints(g.anchor)
        end
        self.geom=g
        self.sectionBounds=sectionBounds(g)
        self.rainStations=nil
        self.routes=A.runoffPaths(self.key,g)
        A.measureRunoff(self.key,self.routes,g)
        self.snowRim=not g.standby and A.snowRimStations(g,self.routes) or nil
        self.canFold=not g.standby and not g.uiShape and g.anchorAtlas
            and (self.key=="player" or self.key=="target" or self.key=="actionbar")
        self.heatStrokes,self.contactStrokes,self.contactGeometry=nil,nil,nil
    end
    self.active=true
    return changed
end

function Overhang:useTargetStandby(g)
    -- The normal binding pass already attached this addon-owned frame to
    -- the secure button's decorative texture at the measured scale.
    local old=self.geom
    if not self.frame or not old or old.anchor~=g.anchor or old.scale~=g.scale then return end
    if old~=g then
        self:clearBrush()
        self.geom,self.routes=g,{}
        self.snowRim,self.canFold=nil,nil
        self.sectionBounds,self.rainStations,self.drawnState=nil,nil,nil
        self.heatStrokes,self.contactStrokes,self.contactGeometry=nil,nil,nil
    end
    self.retryInCombat=true
end
-- A clipped replacement rail can be just a single underline or a short arc.
-- Project all four vertices on its end planes and its outward band. This
-- applies to moving debris, mist and drops as well as stationary material.
local function insideSection(bounds,x,y,nx,ny,hw,hh)
    for _,s in ipairs(bounds) do
        local dx,dy=x-s.cx,y-s.cy
        if s.r then
            local u,v=abs(dx*ny-dy*nx),abs(dx*nx+dy*ny)
            -- Measure from this arc's center; a capsule's two ends have
            -- different centers even though they share a texture anchor.
            local nearU,nearV=max(0,u-hw),max(0,v-hh)
            if nearU*nearU+nearV*nearV>=s.inner2 and (u+hw)^2+(v+hh)^2<=s.outer2
                and dx*s.ax+dy*s.ay+.001>=hw*abs(ny*s.ax-nx*s.ay)+hh*abs(nx*s.ax+ny*s.ay)
                and dx*s.bx+dy*s.by+.001>=hw*abs(ny*s.bx-nx*s.by)+hh*abs(nx*s.bx+ny*s.by) then
                return true
            end
        else
            local aligned=abs(nx*s.nx+ny*s.ny)
            local across=abs(ny*s.nx-nx*s.ny)
            local along=abs(dx*s.ny-dy*s.nx)
            if along+hw*aligned+hh*across<=s.half+.001 then
                local offset=dx*s.nx+dy*s.ny
                local reach=hw*across+hh*aligned
                if offset>=reach-.001 and offset+reach<=A.maxOverhang+.001 then return true end
            end
        end
    end
end
local function visible(g)
    if not (A.edgeVisible(g.owner) and A.edgeVisible(g.anchor)) then return false end
    local atlas=A.edgeAtlas(g.anchor)
    if g.standby then
        if not A.nativeTargetAtlas[atlas] or not A.targetStandbyVisible() then return false end
    elseif g.anchorAtlas and atlas~=g.anchorAtlas then return false end
    if not g.uiShape then
        local host=g.owner
        if host.AddAnim and host.AddAnim:IsPlaying() then return false end
        if A.edgeVisible(host.Shine) or A.edgeVisible(host.Glow) then return false end
    end
    local alpha=g.owner:GetEffectiveAlpha()
    local parentAlpha=UIParent:GetEffectiveAlpha()
    if not A.finite(alpha) or not A.finite(parentAlpha) or parentAlpha<=0 then return false end
    local artAlpha=g.anchor.GetEffectiveAlpha and g.anchor:GetEffectiveAlpha() or alpha
    if not A.finite(artAlpha) then return false end
    if g.uiShape then alpha=min(alpha,artAlpha) end
    return true,min(1,max(0,alpha/parentAlpha)),min(1,max(0,artAlpha/parentAlpha))
end
function Overhang:sourceVisible()
    if not self.active then return false end
    local ok,shown,alpha,artAlpha=pcall(visible,self.geom)
    if ok and shown then
        if alpha~=self.ownerAlpha then
            self.frame:SetAlpha(alpha); self.ownerAlpha=alpha
        end
        if artAlpha~=self.contactAlpha then
            self.contactAlpha=artAlpha
            if self.contactFrame then self.contactFrame:SetAlpha(artAlpha) end
        end
        return true
    end
    return false
end

local function anchorChanged(g)
    local w,h=g.anchor:GetSize()
    local scale=g.anchor:GetEffectiveScale()/UIParent:GetEffectiveScale()
    if not (A.finite(w) and A.finite(h) and A.finite(scale)) then return true end
    return w~=g.width or h~=g.height or abs(scale-g.scale)>.0001
end
function Overhang:needsLayout()
    if not self.active then return false end
    local ok,changed=pcall(anchorChanged,self.geom)
    return not ok or changed
end

local function getSprite(self,family,index,layer,add,owner)
    local group=self.pool[family]
    if not group then group={}; self.pool[family]=group end
    local r=group[index]
    if r then return r end
    local t=owner:CreateTexture(nil,"ARTWORK",nil,layer)
    if owner==self.contactFrame then t:AddMaskTexture(self.contactMask) end
    t:SetBlendMode(add and "ADD" or "BLEND"); t:Hide()
    r={t=t,owner=owner}; group[index]=r
    return r
end
local function slots(g,face,spacing,limit)
    local group=g.groups[face]
    if not group or #group==0 then return 0 end
    return min(limit,max(1,math.ceil(group.length/spacing)))
end
local function placement(self,seed,i,count)
    local k=A.hash(seed,self.salt+137*i)
    return (i-.86+.72*A.unit(k,19))/count,1+math.floor(3*A.unit(k,403)),A.unit(k,661)
end
local function setQuad(r,x,y,nx,ny,w,h)
    local t=r.t
    if x~=r.x or y~=r.y then t:SetPoint("CENTER",r.owner,"CENTER",x,y); r.x,r.y=x,y end
    if r.nx==nx and r.ny==ny and r.w==w and r.h==h then return end
    local hw,hh=w*.5,h*.5
    local bx,by=abs(ny)*hw+abs(nx)*hh,abs(nx)*hw+abs(ny)*hh
    t:SetSize(2*bx,2*by)
    -- An upward-facing deposit uses the texture's native quad. Resizing it
    -- needs no vertex writes unless the same pooled sprite was rotated before.
    if nx==0 and ny==1 and (not r.nx or r.nx==0 and r.ny==1) then
        r.nx,r.ny,r.w,r.h=nx,ny,w,h
        return
    end
    -- Vertex indices and order correspond to Blizzard_FrameXMLBase/Constants.lua.
    -- The four corners form an actual oriented quad. Thin snow deposits retain
    -- their aspect ratio on a sloping bezel without rotating a square UV crop.
    local tx,ty=ny*hw,-nx*hw
    local ox,oy=nx*hh,ny*hh
    t:SetVertexOffset(1,-tx+ox+bx,-ty+oy-by)
    t:SetVertexOffset(2,-tx-ox+bx,-ty-oy+by)
    t:SetVertexOffset(3, tx+ox-bx, ty+oy-by)
    t:SetVertexOffset(4, tx-ox-bx, ty-oy+by)
    r.nx,r.ny,r.w,r.h=nx,ny,w,h
end

local function compassClear(self,x,y,w,height)
    local circle=self.geom.segments[1]
    x,y=x-circle.cx,y-circle.cy
    local degree=math.deg(math.atan2(y,x))
    local dist=min(abs((degree-self.bearing+45)%90-45),abs((degree+self.bearing+45)%90-45))
    local radius=sqrt(x*x+y*y)
    local spread=math.asin(min(1,sqrt(w*w+height*height)/(2*max(.001,radius))))
    return dist>=12+math.deg(spread)
end
function Overhang:guardCompass()
    if not self.active or not self.geom.rotating then return end
    local ok,angle=pcall(GetPlayerFacing)
    if not ok or not A.finite(angle) then self:hide(); return end
    local bearing=math.deg(angle)
    if bearing==self.bearing then return end
    self.bearing=bearing
    self.compassDirty=true
    -- A heading change can put a native marker under a previously safe quad
    -- between weather ticks. Hide it on this frame; redraw exposed stations
    -- during the ordinary material pass, including a completely dry hot ring.
    for _,route in ipairs(self.routes) do
        local base,crest=route.sandBase,route.sandCrestPose
        if base then
            base.occluded=base.pass~=self.pass or not compassClear(self,base.x,base.y,base.w,base.h)
            base.crestOccluded=not crest or crest.pass~=self.pass or not compassClear(self,crest.x,crest.y,crest.w,crest.h)
        end
    end
    for _,group in pairs(self.pool) do
        for _,r in pairs(group) do
            local base=r.sandBase
            local detached=base and (base.occluded or (r.crestFace or r.sandShare=="slipMass") and base.crestOccluded)
            local ice=r.pendant
            if ice and not compassClear(self,ice.x,ice.y,ice.w,ice.h) then detached=true end
            local basin=r.rippleBasin
            if basin and not compassClear(self,basin.x,basin.y,basin.w,basin.h) then detached=true end
            local outlet=r.rainOutlet
            if outlet and not compassClear(self,outlet.x,outlet.y,3,2) then detached=true end
            if r.shown and (detached or not compassClear(self,r.x,r.y,r.w,r.h)) then
                r.t:Hide(); r.shown=false
            end
        end
    end
end
local function clearQuad(self,x,y,nx,ny,w,height)
    if self.bearing and not compassClear(self,x,y,w,height) then return false end
    if self.sectionBounds and not insideSection(self.sectionBounds,x,y,nx,ny,w*.5,height*.5) then return false end
    return A.edgeClear(self.geom,x,y,nx,ny,w*.5,height*.5)
end
Overhang.clearQuad=clearQuad

-- Every path and surface uses this final quad check, including shadows and
-- diagonally oriented rivulets. Only addon-owned textures are mutated.
local function quad(self,family,i,layer,asset,x,y,nx,ny,w,height,alpha,red,green,blue,add,flip,owner,flight,seed,u0,u1)
    alpha=math.floor(min(1,max(0,alpha))*2048+.5)/2048
    if alpha<.007 or w<.25 or height<.15 or not clearQuad(self,x,y,nx,ny,w,height) then return end
    local r=getSprite(self,family,i,layer,add,owner or self.frame)
    if flight then
        r.flight,r.flightSeed=flight,seed
        if self.swats and self:isSwatted(family,i,flight,seed) then return end
    end
    setQuad(r,x,y,nx,ny,w,height)
    local t=r.t
    if r.asset~=asset then t:SetTexture(media..A.materialTexture(asset)); r.asset=asset end
    local left,right=u0 or 0,u1 or 1
    if flip then left,right=1-left,1-right end
    if left~=(r.uvLeft or 0) or right~=(r.uvRight or 1) then t:SetTexCoord(left,right,0,1) end
    r.uvLeft,r.uvRight,r.flip=left,right,flip
    if r.red~=red or r.green~=green or r.blue~=blue then
        t:SetVertexColor(red,green,blue); r.red,r.green,r.blue=red,green,blue
    end
    if r.alpha~=alpha then t:SetAlpha(alpha); r.alpha=alpha end
    if not r.shown then t:Show(); r.shown=true end
    r.pass=self.pass
    if owner and owner==self.contactFrame then self.contactPaint=self.pass end
    return r
end

local function contactLayer(self)
    local g=self.geom
    local f=self.contactFrame
    if self.contactCheck==self.pass then return self.paintFrame end
    self.contactCheck,self.paintFrame=self.pass,nil
    -- Keep using an existing mask in combat. A newly hot or humid frame
    -- can draw its outer rim until it is safe to anchor a new contact layer.
    if InCombatLockdown and InCombatLockdown() then
        self.paintFrame=self.contactGeometry==g and f or nil
        return self.paintFrame
    end
    if not f then
        f=CreateFrame("Frame",nil,UIParent)
        f:Hide(); f:EnableMouse(false); f:EnableMouseWheel(false)
        self.contactMask=f:CreateMaskTexture()
        self.contactMask:SetAllPoints(f)
        self.contactFrame=f; A.ownedFrames[f]=true
    end
    if self.contactGeometry~=g then
        f:SetScale(g.scale)
        f:ClearAllPoints(); f:SetAllPoints(g.anchor)
        -- SetAtlas loads the native slice margins too, so the action-bar
        -- mask stretches exactly like BorderArt in horizontal and tall layouts.
        self.contactMask:SetAtlas(g.anchor:GetAtlas(),false)
        f:SetAlpha(self.contactAlpha or 1)
        self.contactGeometry=g
    end
    local artParent=g.anchor:GetParent()
    local strata,level=artParent:GetFrameStrata(),artParent:GetFrameLevel()+1
    if f:GetFrameStrata()~=strata then f:SetFrameStrata(strata) end
    if f:GetFrameLevel()~=level then f:SetFrameLevel(level) end
    self.paintFrame=f
    return f
end
local function condensedMetal(self,s,film,fx,strokes,f,family)
    local index=0
    for _,stroke in ipairs(strokes) do
        -- Wide, continuous rails retain the grain size of small painted
        -- patches. Their long atlas-masked contact strip supplies the clearance.
        local n=min(40,math.ceil(stroke.w/23))
        local width=stroke.w/n
        for i=1,n do
            index=index+1
            local q=A.unit(s.seed,self.salt+index*71)
            local amount=s.brush and A.brushedSite(s,self.key,"outer","condensation",index) or film
            local threshold=i==1 and 0 or .63*q
            local cover=A.smooth((amount-threshold)/.30)
            if cover>0 then
                local along=((i-.5)/n-.5)*stroke.w
                local nx,ny=stroke.nx,stroke.ny
                local x,y=stroke.x+along*ny,stroke.y-along*nx
                local variant=1+math.floor(A.unit(s.seed,self.salt+index*141)*2)
                local h=stroke.h or 2.4
                if not f then x,y=x+nx*h*.5,y+ny*h*.5 end
                quad(self,family,index,1,"Condensate"..variant,x,y,nx,ny,
                    width*(.83+.17*cover),h,fx*cover*(.22+.73*amount),.92,.98,1,false,q<.5,f)
            end
        end
    end
end
local function surfaceMetal(self,s,fx)
    local glow=s.glow or 0
    -- The map and tracker already have their own guarded native material pass.
    local outer=self.geom.uiShape
    local film=(outer or self.key~="minimap" and self.key~="tracker") and s.condensation or 0
    if glow<.006 and film<.006 then return end
    if not self.heatStrokes then
        self.heatStrokes,self.contactStrokes=A.heatStrokes(self.key,self.geom,self.routes)
    end
    local hasContact=#self.contactStrokes>0
    local h=hasContact and (2.1+1.6*glow) or (3+2.6*glow)
    local green,blue=.88-.18*glow,.70-.21*glow
    if glow>=.006 then
        for i,stroke in ipairs(self.heatStrokes) do
            local nx,ny=stroke.nx,stroke.ny
            local offset=h*.5-(outer and 0 or hasContact and .78 or .40)
            quad(self,"heatRim",i,-5,"HeatRim",stroke.x+nx*offset,stroke.y+ny*offset,
                nx,ny,stroke.w,h,fx*glow*stroke.shade*(hasContact and .48 or .68),1,green*.89,blue*.78)
        end
    end
    if hasContact then
        local f=contactLayer(self)
        if not f then return end
        if glow>=.006 then
            for i,stroke in ipairs(self.contactStrokes) do
                quad(self,"heatContact",i,0,"HeatContact",stroke.x,stroke.y,stroke.nx,stroke.ny,
                    stroke.w,stroke.h,fx*glow*.75,1,.64-.32*glow,.33-.25*glow,false,false,f)
            end
        end
        if film>=.006 then condensedMetal(self,s,film,fx,self.contactStrokes,f,"condensate") end
    else
        if outer and film>=.006 then condensedMetal(self,s,film,fx,self.heatStrokes,nil,"rimCondensate") end
    end
end

-- width/depth are the evaporating material's actual footprint. Root the narrow
-- end inside it, even at a lower pocket. There the warm plume leaves the
-- exposed flank and rises towards the lip. Projecting the entire rotated quad
-- on the surface normal and tangent keeps it outside the HUD and compass gaps.
function Overhang:vapor(family,i,seed,x,y,nx,ny,width,depth,room,side,rate,fx)
    if not rate or rate<.001 or width<1.6 then return end
    if not clearQuad(self,x+nx*depth*.5,y+ny*depth*.5,nx,ny,width,depth) then return end
    local q=A.unit(seed,self.salt+31*i)
    local variant=1+math.floor(3*A.unit(seed,self.salt+67*i))
    local phase=self.vaporFlow and 2*pi*(self.vaporFlow*(.72+.24*q)+q)
    local wave=phase and sin(phase) or 0
    local billow=phase and .5-.5*cos(phase) or .40
    local amount=sqrt(rate)
    local w=(3.0+4.3*amount)*(.80+.14*q+.12*billow)
    local h=(8+11*amount)*(.78+.12*q+.22*billow)
    if not phase then w=w*.79; h=h*.66 end
    local under=ny<-.35
    local dx,dy
    if under then
        side=abs(nx)>.12 and (nx<0 and -1 or 1) or side or (x<0 and -1 or 1)
        dx=side*(.98+.09*wave)
        dy=.47+.54*abs(nx)+.065*wave
    else
        dx=nx*.48+.22*(q-.5)+.095*wave
        dy=1
    end
    local length=sqrt(dx*dx+dy*dy)
    dx,dy=dx/length,dy/length
    local rootN=depth*(under and .80 or .56)
    local rootT=under and ((ny*side>=0 and 1 or -1)*.25*width) or (q-.5)*.16*width
    local normal=nx*dx+ny*dy
    local tangent=abs(ny*dx-nx*dy)
    if tangent>.00001 then w=min(w,(under and .86 or 1.95)*rootN/tangent) end
    local halfNormal=tangent*w*.5
    if normal>.00001 then h=min(h,(A.maxOverhang-rootN-halfNormal)/normal)
    elseif normal<-.00001 then h=min(h,(rootN-halfNormal)/-normal) end
    if room and tangent>.00001 then h=min(h,(room-abs(rootT)-abs(normal)*w*.5)/tangent) end
    if h<1.8 or w<1.35 or room and abs(rootT)+abs(normal)*w*.5>room then return end
    x=x+nx*rootN+ny*rootT
    y=y+ny*rootN-nx*rootT
    local alpha=fx*rate^.70*(phase and (.36+.055*billow) or .35)
    return quad(self,family,i,3,"HeatVapor"..variant,x+dx*h*.5,y+dy*h*.5,dx,dy,w,h,alpha,
        .97,.97,1,false,q<.5)
end

local function sectorRoom(g,x,y)
    if not g.segments[1].r then return end
    for _,seg in ipairs(g.segments) do
        if seg.r then
            local a=math.atan2(y-seg.cy,x-seg.cx)%(2*pi)
            if a>=seg.a and a<=seg.b then return seg.r*min(a-seg.a,seg.b-a) end
        end
    end
    return 0
end

local strikeStations={0,.14,.29,.45,.56,.68}
local function sandStrike(self,s,i,x,y,nx,ny,room,wind,amount,density,fx,reduced)
    if not clearQuad(self,x+nx*.65,y+ny*.65,nx,ny,2,1.3) then return end
    local seed=A.hash(s.blowSeed or s.seed,self.salt+137*i)
    local q=A.unit(seed,593)
    local vx,vy=wind,-(.41+.24*q)
    local length=sqrt(vx*vx+vy*vy)
    vx,vy=vx/length,vy/length
    local incidence=-(vx*nx+vy*ny)
    if incidence<.09 then return end
    -- Flow integrates the actual wind strength, so a change of pressure does
    -- not reset a grain halfway through its flight. Each station has its own
    -- phase. The downwind head reaches the metal before the grain rebounds.
    local phase=reduced and .59 or (s.flow*(.89+.31*q)+A.unit(seed,107))%1
    local hit=.61
    local w,h,dx,dy,family
    if phase<=hit then
        local remaining=1-phase/hit
        w=(3.9+5.9*amount)*(.57+.43*remaining)
        h=1.6+1.9*amount
        local distance=remaining*(3.8+10.5*amount)+w*.39
        dx,dy=-vx*distance,-vy*distance
        family="sandStrike"
    else
        local t=(phase-hit)/(1-hit)
        -- Reflect the impact off this specific tangent. A wall kicks grit
        -- a little upward while a level top sends it skipping across the lip.
        vx=vx+1.68*incidence*nx
        vy=vy+1.68*incidence*ny+.46*(1-abs(ny))
        length=sqrt(vx*vx+vy*vy)
        vx,vy=vx/length,vy/length
        w,h=(3.3+3.9*amount)*(.69+.31*t),1.6+1.4*amount
        local distance=t*(3.8+6.6*amount)+w*.18
        dx,dy=vx*distance,vy*distance+(.7+amount)*4*t*(1-t)
        family="sandBounce"
    end
    local normal=nx*vx+ny*vy
    local tangent=ny*vx-nx*vy
    local halfNormal=(abs(normal)*w+abs(tangent)*h)*.5
    local halfTangent=(abs(tangent)*w+abs(normal)*h)*.5
    if room and abs(dx*ny-dy*nx)+halfTangent>room then return end
    local outward=dx*nx+dy*ny
    local adjustment=min(A.maxOverhang-halfNormal,max(halfNormal,outward))-outward
    local edgeFade=reduced and .46 or min(1,phase/.12,(1-phase)/.18)
    local variant=1+math.floor(A.unit(seed,271)*2)
    local flight=math.floor(s.flow*(.89+.31*q)+A.unit(seed,107))
    local r=quad(self,family,i,2,"SandStrike"..variant,x+dx+nx*adjustment,y+dy+ny*adjustment,
        -vy,vx,w,h,fx*density*edgeFade*(.59+.40*amount),1,.97,.89,nil,nil,nil,flight,seed)
    if r then r.brushNX,r.brushNY=nx,ny end
end
local function sandstorm(self,s,fx,reduced)
    local amount=s.sandImpact or 0
    if amount<.012 then return end
    -- Reduced motion keeps a cluster at the impact point. Its density follows
    -- the sustained sand load while individual gusts pass.
    if reduced and (s.blow or 0)>.015 then amount=s.blow end
    local wind=s.windX
    if abs(wind)<.015 then wind=s.windBearing or 1 end
    wind=wind<0 and -1 or 1
    local route
    for _,r in ipairs(self.routes) do
        if r.side==-wind then route=r; break end
    end
    for i,p in ipairs(strikeStations) do
        local density=A.smooth((amount-.018-(i-1)*.142)/.21)
        if density>0 then
            local x,y,nx,ny,visible,room
            if route then
                x,y,nx,ny,visible,room=A.runoffPoint(route,p)
            else
                -- A single open minimap sector may have no complete downhill
                -- route. The remaining measured lip can still catch wind.
                local u=.12+p*.34
                x,y,nx,ny=A.edgePoint(self.geom,"top",wind>0 and u or 1-u,7)
                visible=x and (abs(nx)<.12 or nx*wind<0)
                if visible then room=sectorRoom(self.geom,x,y) end
            end
            if visible then sandStrike(self,s,i,x,y,nx,ny,room,wind,amount,density,fx,reduced) end
        end
    end
end

local function siteVapor(self,family,i,site,face,count,width,depth,fx,slide)
    if not site.steam or i>count then return end
    local seed=site.steamShape or site.shape
    local u=placement(self,seed,i,count)
    local x,y,nx,ny,w,clearance=A.edgePoint(self.geom,face,u,width,slide)
    if not x then return end
    if clearance then depth=min(depth,clearance) end
    local room=sectorRoom(self.geom,x,y)
    self:vapor(family,i,seed,x,y,nx,ny,w,depth,room,nil,site.steam,fx*.88)
end

local function sprite(self,family,i,layer,asset,face,u,width,height,lift,alpha,red,green,blue,add,flight,seed,slide,flip)
    if alpha<.0068 then return end
    local x,y,nx,ny,w,clearance=A.edgePoint(self.geom,face,u,width,slide)
    if not x then return end
    if clearance then
        height=min(height,clearance)
        lift=min(lift,clearance-height)
    end
    local distance=min(max(0,lift),A.maxOverhang-height)+height*.5
    if self.geom.uiShape=="round" then
        local radius=self.geom.segments[1].r
        local outer=radius+A.maxOverhang
        local far=radius+distance+height*.5
        w=min(w,2*sqrt(max(0,(outer-far)*(outer+far))))
    end
    return quad(self,family,i,layer,asset,x+nx*distance,y+ny*distance,nx,ny,w,height,alpha,red,green,blue,add,
        flip,nil,flight,seed)
end

local function light(self,s,l,fx)
    local g=self.geom
    for _,face in ipairs({"top","bottom","side"}) do
        local n=slots(g,face,58,8)
        for i=1,n do
            local u=(i-.5)/n
            local _,_,nx,ny=A.edgePoint(g,face,u,1)
            local incident=max(0,nx*l.x+ny*l.y)
            local width=g.groups[face].length/n*1.12
            local alpha=l.power*(.23+.62*incident)*(1+.3*s.wet)
            sprite(self,"light"..face,i,-6,"OverRim",face,u,width,2.4,0,fx*alpha,l.r,l.g,l.b,true)
        end
    end
end

-- The outer plate sits behind the native HUD. Fold the painted base of
-- that same plate over the gilt using the HUD atlas as the foreground mask.
local function fold(self,family,i,patch,depth)
    if not patch or not self.canFold then return end
    local f=contactLayer(self)
    if not f then return end
    local nx,ny=patch.nx,patch.ny
    local rootX,rootY=patch.x-nx*patch.h*.5,patch.y-ny*patch.h*.5
    local overlap=.6
    local width=patch.w
    for attempt=1,3 do
        local offset=(overlap-depth)*.5
        local front=quad(self,family,i,1,patch.asset,rootX+nx*offset,rootY+ny*offset,
            -nx,-ny,width,depth+overlap,patch.alpha,patch.red*.94,patch.green*.97,patch.blue,
            false,not patch.flip,f)
        if front then
            front.brushShape,front.brushNX,front.brushNY=patch.brushShape,nx,ny
            return
        end
        depth=depth*.5
        width=width*.82
    end
end

local function rimDeposits(self,s,fx,reduced)
    if not self.snowRim then return end
    for station=1,6 do
        local rail=self.snowRim[station]
        -- A curved shoulder shares its adjacent flank's load and brush slot.
        local shoulder=station>4
        local i=shoulder and station-4 or station
        local site=s.sites.snow[i]
        local mass=s.brush and A.brushedSite(s,self.key,"outer","snow",i) or site.mass
        if rail and mass<=.025 and not shoulder then
            local frost=s.sites.frost[i].mass
            if frost>.025 and self.coldPalette then
                local width=min(rail.width,4+22*frost)
                local depth=min(width*.32,1+5*frost)
                local nx,ny=rail.nx,rail.ny
                local patch=quad(self,"rimRime",i,0,A.depositStage(self.coldPalette,frost),
                    rail.x+nx*depth*.5,rail.y+ny*depth*.5,nx,ny,width,depth,fx*frost^.65,.77,.94,1)
                fold(self,"rimRimeFold",i,patch,.7+1.6*frost)
            end
        elseif rail and mass>.025 then
            local nx,ny=rail.nx,rail.ny
            local width=min(rail.width,4+26*mass^.65)
            -- Preserve the shallow profile of the snow plates even on a
            -- narrow, curved bevel. Thick near-square patches look detached.
            local depth=min(1.2+8*mass^.75,width*(shoulder and .55 or .37))
            local x,y=rail.x+nx*depth*.5,rail.y+ny*depth*.5
            local fall,phase=0,nil
            if not reduced and site.shedRemaining then
                local offset
                offset,phase=A.snowSlide(site)
                fall=min(abs(offset)*1.5,A.maxOverhang-depth-1)
            end
            -- Release follows gravity even on a vertical wall. Check the
            -- swept bounds so snow cannot pass through a label or a button.
            if fall==0 or clearQuad(self,x,y-fall*.5,nx,ny,
                width+abs(nx)*fall,depth+abs(ny)*fall) then
                local thaw=self.snowPalette==A.paletteSequences.thaw
                local sequence,load=self.snowPalette,mass
                if phase and not thaw and A.paletteSequences.fracture then
                    sequence,load=A.paletteSequences.fracture,phase
                end
                local asset=A.depositStage(sequence,load) or "OverBank1"
                local patch=quad(self,shoulder and "shoulderSnow" or "rimSnow",i,-2,asset,x,y-fall,nx,ny,width,depth,
                    fx*min(1,mass*4),.90,.96,1)
                if patch then
                    patch.brushShape=site.shape
                    if fall<.1 then fold(self,shoulder and "shoulderFold" or "rimFold",i,patch,1.3+3.4*mass) end
                end
            end
        end
    end
end

local function deposits(self,s,l,fx,reduced)
    local g=self.geom
    local top=slots(g,"top",24,A.slots)
    local snowFace=g.groups.snow and "snow" or "top"
    local snowCount=slots(g,snowFace,18,A.slots)
    if snowFace=="top" then snowCount=top end
    for i=1,snowCount do
        local site=s.sites.snow[i]
        local slide,release
        if not reduced and site.shedRemaining then slide,release=A.snowSlide(site) end
        local snow=s.brush and A.brushedSite(s,self.key,"outer","snow",i) or site.mass
        local width,depth=7,.8
        if snow>0 then
            local u,v,q=placement(self,site.shape,i,snowCount)
            -- The center of a ledge holds a thin broken dusting. Its large
            -- load-bearing cornices live at the measured shoulders.
            local _,_,nx,ny=A.edgePoint(g,snowFace,u,1)
            local m=snow*(.32+.46*max(0,ny)^2)
            local w=min(g.groups.top.length/top*.94,(7+45*m^.71)*(.83+.31*q))
            local h=(1.2+11*m^.76)*(.8+.34*q)
            if g.portraitRim then
                -- Each site starts as a few grains. Changes in load widen
                -- the patch before raising it, leaving gaps even in heavy
                -- snow. On the arc the release follows its downhill side.
                if slide and math.abs(nx)>.05 then slide=nx<0 and abs(slide) or -abs(slide) end
                local footprint=(.37+.57*q)*g.groups.top.length/top
                w=2+footprint*(1-math.exp(-3.2*m))
                h=.65+(3.4+4*q)*m^.83
            end
            if snowFace=="snow" then
                -- Extend loaded patches along the metal and let light loads
                -- reveal the individual sites. Each site's growth and shed
                -- cycle remains independent of the length of the bar.
                local span=g.groups.snow.length/snowCount
                w=min(span*(.78+.35*q),7+span*1.48*m^.64)
                h=(1.3+13*m^.76)*(.65+.70*q)
            end
            if not site.steamShape or site.steamShape==site.shape then width,depth=w,h end
            local r=.78+.20*l.sun+.15*l.dusk
            local gr=.84+.14*l.sun+.025*l.moon
            local cover=fx*min(1,12*m)*(.19+.83*m^.50)
            local asset=release and self.snowPalette~=A.paletteSequences.thaw and A.depositStage(A.paletteSequences.fracture,release)
            asset=asset or A.depositStage(self.snowPalette,snow) or "OverBank"..v
            local patch=sprite(self,"bank",i,-2,asset,snowFace,u,w,h,0,cover,r,gr,.97,nil,nil,nil,slide)
            if patch then
                patch.brushShape=site.shape
                fold(self,"bankFold",i,patch,.8+3.6*snow)
            end
            sprite(self,"bridges",i,-1,"OverBridge"..v,snowFace,u,w,h,0,
                fx*A.smooth((m-.18)/.56)*(1-.96*s.melt),r,gr,.97,nil,nil,nil,slide)
            local shine=fx*m*l.sun*(.18+.18*s.melt)
            sprite(self,"snowlight",i,2,"OverGlint",snowFace,u,7+7*q,2.2+h*.25,h*.43,shine,1,.92,.72,nil,nil,nil,slide)
        end
        siteVapor(self,"snowSteam",i,site,snowFace,snowCount,width,depth,fx,slide)
    end
    local all=slots(g,"all",33,A.slots)
    for i=1,all do
        local ice=s.sites.frost[i]
        if ice.mass>0 then
            local u,v=placement(self,ice.shape,i,all)
            local m=ice.mass
            local asset=self.coldPalette and A.depositStage(self.coldPalette,m) or "OverRime"..v
            local rime=sprite(self,"ice",i,0,asset,"all",u,4+19*m,2+9*m,0,fx*m^.63*.9,.77,.94,1)
            fold(self,"rimeFold",i,rime,.6+2*m)
        end
        local iceMass=ice.steamShape and ice.steamShape~=ice.shape and 0 or ice.mass
        siteVapor(self,"frostSteam",i,ice,"all",all,4+19*iceMass,2+9*iceMass,fx)
        local grit=s.sites.dust[i]
        local dust=s.brush and A.brushedSite(s,self.key,"outer","dust",i) or grit.mass
        if dust>0 then
            local u,_,q=placement(self,grit.shape,i,all)
            local patch=sprite(self,"silt",i,-4,"OverGrain","all",u,12+32*dust,2+6*q,0,
                fx*dust^.6*.93,1,.94,.77)
            if patch then patch.brushShape=grit.shape end
        end
        local wet=s.sites.wet[i]
        local liquid=s.brush and A.brushedSite(s,self.key,"outer","wet",i) or wet.mass
        local glaze=s.brush and A.brushedSite(s,self.key,"outer","glaze",i) or wet.ice or 0
        local volume=liquid+glaze
        local width,depth=3,1.3
        if volume>0 then
            local face=wet.zone=="top" and "top" or "all"
            local n=face=="top" and top or all
            if i<=n then
                local u,_,q=placement(self,wet.shape,i,n)
                local m=volume
                local frozen=glaze/m
                local w,h=3+(7+6*q)*m,1.3+3.1*m
                if (not wet.steamShape or wet.steamShape==wet.shape)
                    and (not wet.steamZone or wet.steamZone==wet.zone) then width,depth=w,h end
                local patch=sprite(self,"water",i,0,"OverBead",face,u,w,h,0,
                    fx*(s.film or 1)*m^.48*(1-.32*frozen),.78+.20*l.sun,.91,1)
                if patch then patch.brushShape,patch.brushZone=wet.shape,wet.zone end
                local lens=A.depositStage(A.paletteSequences.glaze,frozen) or "FlowLens"..(i%2+1)
                sprite(self,"frozenBead",i,1,lens,face,u,w,h,0,
                    fx*frozen*m^.48,.85,.96,1)
                sprite(self,"waterlight",i,2,"OverGlint",face,u,5+(7+6*q)*m,2+3.1*m,.6,
                    fx*m^.6*(1-.72*frozen)*(.09+.42*l.sun+.21*l.dusk+.16*l.moon),1,.86+.13*l.moon,.66+.34*l.moon)
            end
        end
        if wet.steam then
            local upper=(wet.steamZone or wet.zone)=="top"
            siteVapor(self,"wetSteam",i,wet,upper and "top" or "all",upper and top or all,width,depth,fx)
        end
    end
end

local function measureRainStations(self)
    local stations={}
    for _,seg in ipairs(self.geom.segments) do
        if seg.len and (seg.face=="bottom" or seg.face=="side") then
            local n=min(seg.face=="side" and 10 or 24,max(1,math.floor(seg.len/17+.5)))
            for i=1,n do
                local id=#stations+1
                local u=(i-.72+.44*A.unit(self.salt,211*id))/n
                local nx,ny,x,y
                if seg.r then
                    local a=seg.a+u*(seg.b-seg.a)
                    nx,ny=cos(a),sin(a)
                    x,y=seg.cx+seg.r*nx,seg.cy+seg.r*ny
                else
                    nx,ny=seg.nx,seg.ny
                    x,y=seg.x1+u*(seg.x2-seg.x1),seg.y1+u*(seg.y2-seg.y1)
                end
                stations[id]={x=x,y=y,nx=nx,ny=ny,room=min(u,1-u)*seg.len,
                    site=(id-1)%A.slots+1}
            end
        end
    end
    return stations
end

local function rainOutlets(self,s,l,fx,reduced,loop)
    if max(s.rain,s.melt)<.012 then return end
    self.rainStations=self.rainStations or measureRainStations(self)
    local seed=s.rainSeed or s.seed
    for i,station in ipairs(self.rainStations) do
        local site=station.site
        local wet=A.brushedSite(s,self.key,"outer","wet",site)
        local supply=max(s.rain*(.34+.66*wet),s.melt*wet)
        local q=A.unit(seed,self.salt+83*i)
        local density=A.smooth((supply-.52*q)/.28)
        local nx,ny=station.nx,station.ny
        if density>0 and clearQuad(self,station.x+nx,station.y+ny,nx,ny,3,2) then
            local phase=A.unit(seed,self.salt+197*i)
            local speed=loop and (1+i%3) or (.56+.92*q)
            local flight=(reduced and 0 or s.flow*speed)+phase
            local p=reduced and .31+.22*phase or flight%1
            local pinch=.48+.19*q
            local fill=A.smooth(p/pinch)
            local release=max(0,(p-pinch)/(1-pinch))
            local w=(1.4+(1.6+1.75*q)*fill)*(1-.20*release)
            local h=(1.3+(3.8+3.1*phase)*fill)*(1-.34*release)
            -- The bulb hangs and falls vertically, including where the
            -- underlying rim curves or runs sideways. Project its whole
            -- footprint and fall onto the measured normal and tangent.
            local halfNormal=(abs(nx)*w+abs(ny)*h)*.5
            local halfTangent=(abs(ny)*w+abs(nx)*h)*.5
            local root=halfNormal+.12+abs(nx)*release*1.1
            local travel=min(11+6*q,A.maxOverhang-root-sqrt(w*w+h*h)*.5)
            if abs(nx)>.001 then travel=min(travel,(station.room-halfTangent)/abs(nx)) end
            if travel>=0 and station.room>=halfTangent then
                local fall=travel*release^2
                local x,y=station.x+nx*root,station.y+ny*root
                -- Guard the intervening space as well as the final drop.
                -- A hidden strip of metal cannot drip through a quest label.
                if clearQuad(self,x,y-fall*.5,0,-1,w,h+fall) then
                    local fade=reduced and .78 or min(1,p/.09,(1-p)/.17)
                    local r=quad(self,"rainOutlets",i,1,"OverDrop",x,y-fall,0,-1,w,h,
                        fx*density*fade*(.81+.16*l.sun),.75+.17*l.sun,.91,1,nil,nil,nil,math.floor(flight),seed)
                    if r then r.brushNX,r.brushNY,r.rainOutlet=nx,ny,station end
                end
            end
        end
    end
end

local function precipitation(self,s,l,fx,reduced,loop)
    local g=self.geom
    local n=slots(g,"top",19,12)
    local snowFace=g.groups.snow and "snow" or "top"
    local count=slots(g,snowFace,19,12)
    local rainCount=self.effectTier==1 and min(3,n) or n
    for i=1,max(n,count) do
        local amount=A.smooth(s.fall*(count+1)-(i-1)*.86)
        if i<=count and amount>0 then
            -- In light snow the first active flakes span both halves of
            -- the ledge, with separate arrival times along the same edge.
            local station=i%2==1 and (i+1)/2 or math.ceil(count/2)+i/2
            local u,v,q=placement(self,s.fallSeed or s.seed,station,count)
            local asset=A.depositStage(A.paletteSequences.flake,q) or "OverFlake"..v
            local stagger=(q+.382*i)%1
            local flight=s.flow*(loop and (1+i%2) or (.57+.41*q))+stagger
            local phase=reduced and stagger or flight%1
            local envelope=reduced and .70 or min(1,phase/.17,(1-phase)/.17)
            local size=3.3+3.3*q+s.fall
            local drift=reduced and 0 or (.018*s.windX+.007*sin(2*pi*phase+q))*(1-phase)
            if snowFace=="snow" then
                local x,y,nx,ny,w,room=A.edgePoint(g,snowFace,u+drift,size)
                local side=ny==0
                local extent=min(w,side and A.maxOverhang or room)
                local rise=(1-phase)*min(12+3*q,side and 12 or room-extent)
                quad(self,"flakes",i,1,asset,x+nx*(extent*.5+.08),y+ny*extent*.5+rise,
                    0,1,extent,extent,fx*amount*envelope*.98,.87,.94,1,nil,nil,nil,math.floor(flight),s.fallSeed or s.seed)
            else
                sprite(self,"flakes",i,1,asset,"top",u+drift,size,size,(1-phase)*(12+3*q),
                    fx*amount*envelope*.98,.87,.94,1,nil,math.floor(flight),s.fallSeed or s.seed)
            end
        end
        local fresh=A.smooth(s.rain*(rainCount+1)-(i-1)*.90)
        if i<=rainCount and fresh>0 then
            local u,_,q=placement(self,s.rainSeed or s.seed,i,rainCount)
            local flight=s.flow*(loop and 2 or (1.03+.49*q))+q
            local p=reduced and q or flight%1
            sprite(self,"incoming",i,1,"OverDrop","top",u+.016*(1-p)*s.windX,1.2+1.4*q,3.8+3.8*q,(1-p)*11,
                fx*fresh*(reduced and .42 or sin(pi*p)*.80),.75,.88,1,nil,math.floor(flight),s.rainSeed or s.seed)
        end
    end
    if self.effectTier==3 then
        rainOutlets(self,s,l,fx,reduced,loop)
        return
    end
    -- The periodic capture has a pre-wetted film. During real playback the
    -- corner basins release measured overflow instead of spawning detached
    -- drops at unrelated positions along the bottom of every frame.
    if not loop and #self.routes>0 then return end
    local bottom=slots(g,"bottom",27,A.slots)
    if self.effectTier==1 then bottom=min(2,bottom) end
    for i=1,bottom do
        local wet=s.brush and A.brushedSite(s,self.key,"outer","wet",i) or s.sites.wet[i].mass
        local melt=s.melt*min(1,wet*5)
        local amount=max(s.rain,melt)
        local density=A.smooth(amount*(bottom+1)-(i-1)*.80)
        if melt>s.rain then density=min(1,melt*2.7) end
        if density>0 then
            local seed=melt>s.rain and s.sites.wet[i].shape or (s.rainSeed or s.seed)
            local u,_,q=placement(self,seed,i,bottom)
            local flight=s.flow*(loop and (1+i%2) or (.44+.48*q))+q
            local p=reduced and (.33+.15*q) or flight%1
            local fill=A.smooth(p/.55)
            local detached=max(0,(p-.58)/.42)
            local lift=(10+4*q)*detached^2
            local alpha=min(1,p/.12, (1-p)/.17)
            local w=(1.8+3.9*fill)*(1-.26*detached)
            local h=(1.4+8.0*fill)*(1-.48*detached)
            sprite(self,"drips",i,1,"OverDrop","bottom",u+.011*s.windX*detached,w,h,lift,
                fx*density*alpha*(.87+.13*l.sun),.81+.16*l.sun,.94,1,nil,math.floor(flight),seed)
        end
    end
end

local function sky(self,s,l,fx,reduced,loop,clock,blitz)
    local winter=A.winterAir(s)
    local mist=winter and A.depositStage(A.paletteSequences.mist,s.mist) or "OverMist"
    local n=slots(self.geom,"all",58,6)
    for i=1,n do
        local u,_,q=placement(self,s.mistSeed or s.seed,i,n)
        local wave=reduced and 0 or sin((loop and 2*pi*s.flow or .53*s.flow)+2*pi*q)
        sprite(self,"mist",i,-5,mist,"all",u+.014*wave,34+32*q,8+7*q,1+.8*wave,
            fx*s.mist*(.78+.12*wave),.76+.18*s.blow,.84-.14*s.blow,.94-.36*s.blow)
        local dust=A.smooth(s.blow*(n+1)-(i-1))
        if dust>0 then
            local flight=s.flow*(.5+.26*q)+q
            local p=reduced and q or flight%1
            sprite(self,"sand",i,1,"OverGrain","all",u+.039*(p-.5)*s.windX,13+17*q,4+6*q,1+2*p,
                fx*dust*(reduced and .6 or sin(pi*p)^2),1,.83,.62,nil,math.floor(flight),s.blowSeed or s.seed)
        end
    end
    local gusts=A.paletteSequences.wind
    local airborne=min(s.wind,max(s.fall,s.snow))
    if gusts and winter and not reduced and airborne>.025 then
        local count=slots(self.geom,"top",135,2)
        for i=1,count do
            local u,_,q=placement(self,s.fallSeed or s.seed,i,count)
            local p=(s.flow*(loop and 1 or .59)+q)%1
            sprite(self,"snowWind",i,0,A.depositStage(gusts,p),"top",u,25+16*q,3+4*q,4+4*q,
                fx*.63*airborne*sin(pi*p)^2,.86,.93,1,false,nil,nil,nil,s.windX<0)
        end
    end
    local top=slots(self.geom,"top",40,4)
    for i=1,top do
        local u,_,q=placement(self,s.seed+17,i,top)
        sprite(self,"stars",i,2,"OverGlint","top",u,3+3*q,3+q,1.8+3.2*q,
            fx*l.moon*(.25+.16*q)*(1-.94*s.fall)*(1-.72*s.mist),.70,.83,1)
    end
    if blitz and not reduced and s.kind=="storm" then
        local p=(clock+A.unit(s.seed,17)*13)%11.3
        if p<.45 then
            sprite(self,"flash",1,3,"OverGlint","top",.38,29,8,.3,fx*.55*s.charge*sin(pi*p/.45)^2,.82,.91,1,true)
        end
    end
end

function Overhang:draw(s,l,db,clock,loop,visibilityChecked)
    if not visibilityChecked and not self:sourceVisible() then self:hide(); return end
    if self.drawnState~=s or db.reduced and self.brushSpraying then self:clearBrush() end
    self.brushClock,self.drawnState=clock,s
    self.pass=self.pass+1
    self.compassDirty=nil
    self.bearing=nil
    if self.geom.rotating then
        local ok,angle=pcall(GetPlayerFacing)
        if not ok or not A.finite(angle) then self:hide(); return end
        self.bearing=math.deg(angle)
    end
    self.effectTier=db.effekt or 2
    local fx=A.effectGain[self.effectTier]
    self.snowPalette,self.coldPalette=A.depositPalettes(s)
    self.runoffSnowThaw=A.paletteSequences.thaw and s.runoff and A.runoffSnowThawing(s)
    self.vaporFlow=not db.reduced and s.flow or nil
    light(self,s,l,fx); surfaceMetal(self,s,fx); deposits(self,s,l,fx,db.reduced)
    rimDeposits(self,s,fx,db.reduced)
    A.drawRunoff(self,s,l,fx,db.reduced,loop,quad)
    sandstorm(self,s,fx,db.reduced)
    if A.drawSandWind then A.drawSandWind(self,s,fx,db.reduced,quad) end
    precipitation(self,s,l,fx,db.reduced,loop); sky(self,s,l,fx,db.reduced,loop,clock,db.blitz)
    if self.brushUntil then self:drawBrush(clock,fx,quad) end
    for _,group in pairs(self.pool) do
        for _,r in pairs(group) do
            if r.shown and r.pass~=self.pass then r.t:Hide(); r.shown=false end
        end
    end
    if not self.frame:IsShown() then self.frame:Show() end
    if self.contactFrame then
        if self.contactPaint==self.pass then
            if not self.contactFrame:IsShown() then self.contactFrame:Show() end
        elseif self.contactFrame:IsShown() then self.contactFrame:Hide() end
    end
end
