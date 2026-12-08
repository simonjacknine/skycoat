local addonName, A = ...
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local abs,min,max,floor=math.abs,math.min,math.max,math.floor
-- Opacity is rounded to 1/2048. The first visible step above .007 is 15/2048.
local firstVisibleOpacity=14.5/2048
local pi,sin,cos,sqrt=math.pi,math.sin,math.cos,math.sqrt
local Overhang={}
Overhang.__index=Overhang
A.Overhang=Overhang
Overhang.profile=A.effectProfiles[2]
A.maxOverhang=22

function A.newOverhang(key)
    return setmetatable({key=key,salt=A.moduleSalts[key],pool={},visibleGroups={},retained={},placements={},pass=0},Overhang)
end
-- A stable family keeps its whole previous output without visiting its slots.
-- A fresh paint which neither submits nor retains it retires its visible regions.
function Overhang:retainFamily(name)
    self.retained[name]=self.pass
end
local function hidePresentation(self)
    self.visibilityTick=nil
    if self.effectBinding then A.releaseEdgeEffects(self) end
    if self.snowfallInstance then A.releaseSnowfall(self) end
    if self.active then self:clearBrush() end
    self.drawnState=nil
    if self.frame and self.frame:IsShown() then self.frame:Hide() end
    if self.contactFrame and self.contactFrame:IsShown() then self.contactFrame:Hide() end
    self.compassDirty=nil
end

function Overhang:hide()
    hidePresentation(self)
    self.active=false
    self.compassUnavailable=nil
end

local function suspendCompass(self)
    if not self.compassUnavailable then hidePresentation(self) end
    self.compassUnavailable=true
    self.bearing=nil
end

local function sectionBounds(g,reach)
    if g.uiShape~="round" and g.uiShape~="segments" then return end
    local bounds={}
    for _,s in ipairs(g.segments) do
        if s.r then
            bounds[#bounds+1]={cx=s.cx,cy=s.cy,r=s.r,
                inner2=max(0,(g.capsule and s.r or s.r-1)-.001)^2,
                outer2=(s.r+reach+.001)^2,
                ax=-sin(s.a),ay=cos(s.a),bx=sin(s.b),by=-cos(s.b)}
        elseif s.len then
            bounds[#bounds+1]={cx=(s.x1+s.x2)*.5,cy=(s.y1+s.y2)*.5,
                nx=s.nx,ny=s.ny,half=s.len*.5}
        end
    end
    return bounds
end
function Overhang:bind(g)
    self.visibilityTick=nil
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
        self.compassUnavailable=nil
        if self.effectBinding then A.releaseEdgeEffects(self) end
        if self.snowfallInstance then A.releaseSnowfall(self) end
        self:clearBrush()
        self.drawnState=nil
        if not old or old.scale~=g.scale then self.frame:SetScale(g.scale) end
        if not old or old.anchor~=g.anchor then
            self.frame:ClearAllPoints()
            self.frame:SetAllPoints(g.anchor)
        end
        self.geom=g
        self.geometryVersion=(self.geometryVersion or 0)+1
        self.sectionBounds=sectionBounds(g,self.profile.reach)
        self.rainStations,self.rimLight=nil,nil
        self.routes=A.runoffPaths(self.key,g)
        A.measureRunoff(self.key,self.routes,g,self.profile.reach)
        A.prepareSandWind(self)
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
        self.visibilityTick=nil
        if self.effectBinding then A.releaseEdgeEffects(self) end
        self:clearBrush()
        if self.snowfallInstance then A.releaseSnowfall(self) end
        self.geom,self.routes=g,{}
        A.prepareSandWind(self)
        self.geometryVersion=(self.geometryVersion or 0)+1
        self.sectionBounds,self.rainStations,self.rimLight,self.drawnState=nil,nil,nil,nil
        self.heatStrokes,self.contactStrokes,self.contactGeometry=nil,nil,nil
    end
    self.retryInCombat=true
end
-- A clipped replacement rail can be just a single underline or a short arc.
-- Project all four vertices on its end planes and its outward band. This
-- applies to moving debris, mist and drops as well as stationary material.
local function insideSection(bounds,x,y,nx,ny,hw,hh,band)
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
                if offset>=reach-.001 and offset+reach<=band+.001 then return true end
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
    if A.countBenchmark then A.countBenchmark("New textures",1) end
    if owner==self.contactFrame then
        t:AddMaskTexture(self.contactMask)
        if self.contactCutout then t:AddMaskTexture(self.contactCutout) end
    end
    t:SetBlendMode(add and "ADD" or "BLEND"); t:Hide()
    r={t=t,owner=owner,uvLeft=0,uvRight=1,uvDown=false}; group[index]=r
    r.heatShimmer=family=="heatRim" or family=="heatContact" or nil
    if r.heatShimmer or family=="stars" or family=="snowlight" or family=="waterlight" or family=="driftGlint" then
        r.shineOffset=(self.salt+37*index)%128
    end
    return r
end
local function slots(g,face,spacing,limit)
    local group=g.groups[face]
    if not group or #group==0 then return 0 end
    return min(limit,max(1,math.ceil(group.length/spacing)))
end
local materialPlacement={bank=true,rimSnow=true,ice=true,silt=true,water=true,
    snowSteam=true,frostSteam=true,wetSteam=true,snowPocket=true,rainPocket=true,sandPocket=true}
local function placement(self,seed,i,count,family,face)
    -- Each fixed drawing slot keeps only its current seed, even across long weather sessions.
    family=family or "flakes"
    local slots=self.placements[family]
    if not slots then slots={}; self.placements[family]=slots end
    local site=slots[i]
    local geometry=face and self.geom
    if site and site.seed==seed and site.count==count and site.face==face then
        return site.u,site.variant,site.variation
    end
    if not site then site={}; slots[i]=site end
    local k=A.hash(seed,self.salt+137*i)
    local lane=materialPlacement[family] and A.depositLane(seed,self.salt,i,count) or i
    site.u=(lane-.86+.72*A.unit(k,19))/count
    -- Check alternatives only at birth. A new obstacle can cover an existing
    -- deposit without moving it; removing that obstacle exposes it again.
    if geometry and (geometry.blocks[1] or geometry.disks or geometry.innerRadius) then
        local origin=site.u
        for attempt=0,3 do
            local u=(origin+attempt*.38196601125)%1
            local x,y,nx,ny,w=A.edgePoint(geometry,face,u,18)
            if x and self:clearQuad(x+nx*2,y+ny*2,nx,ny,w,4) then site.u=u; break end
        end
    end
    site.variant=1+math.floor(3*A.unit(k,403))
    site.variation=A.unit(k,661)
    site.seed,site.count,site.face=seed,count,face
    return site.u,site.variant,site.variation
end
-- Opposite corners of a centered quad have opposite offsets. Width or depth
-- can change independently on an inclined rail, leaving one pair untouched.
local function setCorners(r,x1,y1,x2,y2)
    local t=r.t
    local writes=0
    if x1~=r.cornerX1 or y1~=r.cornerY1 then
        t:SetVertexOffset(1,x1,y1)
        t:SetVertexOffset(4,-x1,-y1)
        r.cornerX1,r.cornerY1=x1,y1
        writes=2
    end
    if x2~=r.cornerX2 or y2~=r.cornerY2 then
        t:SetVertexOffset(2,x2,y2)
        t:SetVertexOffset(3,-x2,-y2)
        r.cornerX2,r.cornerY2=x2,y2
        writes=writes+2
    end
    if A.countBenchmark and writes>0 then A.countBenchmark("Edge vertex offsets",writes) end
end
local function setQuad(r,x,y,nx,ny,w,h)
    local t=r.t
    if x~=r.x or y~=r.y then
        t:SetPoint("CENTER",r.owner,"CENTER",x,y)
        if A.countBenchmark then A.countBenchmark("SetPoint",1) end
        r.x,r.y=x,y
    end
    if r.nx==nx and r.ny==ny and r.w==w and r.h==h then return end
    if A.countBenchmark then A.countBenchmark("SetSize",1) end
    if nx==0 and (ny==1 or ny==-1) then
        -- A half-turn fits the native rectangle. Its orientation is applied in UV space.
        t:SetSize(w,h)
        if r.customCorners then
            setCorners(r,0,0,0,0)
            r.customCorners=nil
        end
        r.nx,r.ny,r.w,r.h=nx,ny,w,h
        return
    end
    local hw,hh=w*.5,h*.5
    local bx,by=abs(ny)*hw+abs(nx)*hh,abs(nx)*hw+abs(ny)*hh
    t:SetSize(2*bx,2*by)
    -- Vertex indices and order correspond to Blizzard_FrameXMLBase/Constants.lua.
    -- The four corners form an actual oriented quad. Thin snow deposits retain
    -- their aspect ratio on a sloping bezel without rotating a square UV crop.
    local tx,ty=ny*hw,-nx*hw
    local ox,oy=nx*hh,ny*hh
    setCorners(r,-tx+ox+bx,-ty+oy-by,-tx-ox+bx,-ty-oy+by)
    r.customCorners=true
    r.nx,r.ny,r.w,r.h=nx,ny,w,h
end

local function setUV(r,flip,u0,u1)
    local left,right=u0 or 0,u1 or 1
    if flip then left,right=1-left,1-right end
    local down=r.nx==0 and r.ny==-1
    if left~=r.uvLeft or right~=r.uvRight or down~=r.uvDown then
        if down then r.t:SetTexCoord(right,left,1,0) else r.t:SetTexCoord(left,right,0,1) end
        r.uvLeft,r.uvRight,r.uvDown=left,right,down
    end
    if r.flip~=flip then r.flip=flip end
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
    if not ok or not A.finite(angle) then suspendCompass(self); return end
    self.compassUnavailable=nil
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
            base.occluded=base.pass~=self.terrainPass or not compassClear(self,base.x,base.y,base.w,base.h)
            base.crestOccluded=not crest or crest.pass~=self.terrainPass or not compassClear(self,crest.x,crest.y,crest.w,crest.h)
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
local function clearQuad(self,x,y,nx,ny,w,height,maskedRim)
    if self.bearing and not compassClear(self,x,y,w,height) then return false end
    if self.sectionBounds and not insideSection(self.sectionBounds,x,y,nx,ny,w*.5,height*.5,self.profile.reach) then return false end
    return A.edgeClear(self.geom,x,y,nx,ny,w*.5,height*.5,maskedRim)
end
Overhang.clearQuad=clearQuad

-- A square that cleared every mask, section and obstacle also clears any
-- subsequent quad wholly contained in it. Near an obstruction use the exact
-- check and retry the larger window only after the station has moved.
local function flightClear(self,r,x,y,nx,ny,w,h)
    if not r or self.bearing then return clearQuad(self,x,y,nx,ny,w,h) end
    local ax,ay=abs(nx),abs(ny)
    local hw,hh=(ay*w+ax*h)*.5,(ax*w+ay*h)*.5
    local version=self.geometryVersion
    if r.clearVersion==version and r.clearBlocks==self.geom.blocks and r.clearCount==#self.geom.blocks then
        if abs(x-r.clearX)+hw<=r.clearHW and abs(y-r.clearY)+hh<=r.clearHH then return true end
        if abs(x-r.clearX)<2 and abs(y-r.clearY)<2 then return clearQuad(self,x,y,nx,ny,w,h) end
    end
    r.clearX,r.clearY=x,y
    r.clearVersion,r.clearBlocks,r.clearCount=version,self.geom.blocks,#self.geom.blocks
    if clearQuad(self,x,y,0,1,2*hw+8,2*hh+6) then
        r.clearHW,r.clearHH=hw+4,hh+3
        return true
    end
    r.clearHW,r.clearHH=-1,-1
    return clearQuad(self,x,y,nx,ny,w,h)
end

-- Bound the displacement of every corner against the last submitted quad.
-- The current pose still has to pass clipping, even when its size hardly changed.
local function keepFrostPose(self,r,seed,x,y,nx,ny,w,h)
    if not r.w or self.exactFrost or r.frostSeed~=seed then return false end
    local distance=abs(x-r.x)+abs(y-r.y)+(abs(w-r.w)+abs(h-r.h))*.5
    if nx~=r.nx or ny~=r.ny then
        distance=distance+(r.w+r.h)*.5*(abs(nx-r.nx)+abs(ny-r.ny))
    end
    -- Work in the frame's local units so changing its UI scale preserves the pattern.
    if distance>.0625 then return false end
    -- Reuse a parked pose after a hide/rebind only if the new HUD also clears it.
    return r.frostVersion==self.geometryVersion or clearQuad(self,r.x,r.y,r.nx,r.ny,r.w,r.h)
end

local function shade(self,family,r,alpha,red,green,blue)
    local t=r.t
    if r.shineOffset then
        r.shineBase=alpha
        local step=self.shineStep
        if r.heatShimmer then step=self.heatStep end
        alpha=max(15/2048,A.shineAlpha(alpha,step,r.shineOffset,2048,r.heatShimmer))
    end
    if r.red~=red or r.green~=green or r.blue~=blue then
        t:SetVertexColor(red,green,blue); r.red,r.green,r.blue=red,green,blue
    end
    if r.alpha~=alpha then t:SetAlpha(alpha); r.alpha=alpha end
    if not r.shown then
        t:Show()
        r.shown=true
        if not (self.effectFamilies and self.effectFamilies[family]) then
            self.visibleGroups[family]=self.pool[family]
        end
    end
    r.pass=self.pass
end

local function loadAsset(self,family,i,r,asset,seed,flight)
    local g=A.edgePalette(family,asset)
    local path
    if g then
        path=A.weatherTexture(r,g,seed,(self.salt or 0)+i,flight)
    else
        if r.asset==asset and not r.paletteGroup then return end
        r.paletteGroup,r.palettePath,r.paletteMask=nil,nil,nil
        path=media..asset..".tga"
    end
    r.asset=asset
    if path==r.appliedTexture then return end
    r.t:SetTexture(path)
    r.appliedTexture=path
    if A.countBenchmark then A.countBenchmark("Effect texture assignments") end
end

-- Every path and surface uses this final quad check, including shadows and
-- diagonally oriented rivulets. Only addon-owned textures are mutated.
local function seatQuad(self,x,y,nx,ny,w,h)
    -- Only decorative chrome can accept an inward overlap. If the overlaid
    -- pose touches a protected region, try the original exterior contact.
    local inset=min(A.edgeSeam,.15*h)
    local xx,yy=x-nx*inset,y-ny*inset
    if clearQuad(self,xx,yy,nx,ny,w,h) then return xx,yy end
    if clearQuad(self,x,y,nx,ny,w,h) then return x,y end
end

local function quad(self,family,i,layer,asset,x,y,nx,ny,w,height,alpha,red,green,blue,add,flip,owner,flight,seed,u0,u1,instance,seat)
    if not (alpha>=firstVisibleOpacity) or w<.25 or height<.15 then return end
    local group=self.pool[family]
    local r=group and group[i]
    if seat==true then
        x,y=seatQuad(self,x,y,nx,ny,w,height)
        if not x then return end
    elseif family=="flakes" then
        if not flightClear(self,r,x,y,nx,ny,w,height) then return end
    elseif not clearQuad(self,x,y,nx,ny,w,height,seat=="masked") then return end
    if instance and not A.admitEffectRegion(instance,i,layer,add) then return end
    r=r or getSprite(self,family,i,layer,add,owner or self.frame)
    r.terrainOwner=self.drawingTerrain
    if flight then
        r.flight,r.flightSeed=flight,seed
        if self.swats and self:isSwatted(family,i,flight,seed) then return end
    end
    if family=="ice" then
        if not keepFrostPose(self,r,seed,x,y,nx,ny,w,height) then
            setQuad(r,x,y,nx,ny,w,height)
        end
        r.frostVersion,r.frostSeed=self.geometryVersion,seed
    else setQuad(r,x,y,nx,ny,w,height) end
    if r.asset~=asset or r.paletteGroup and
        (r.paletteSeed~=(seed or self.paletteSeed or 0) or r.paletteCycle~=(self.paletteLoop and 0 or flight)) then
        loadAsset(self,family,i,r,asset,seed or self.paletteSeed or 0,self.paletteLoop and 0 or flight)
    end
    setUV(r,flip,u0,u1)
    shade(self,family,r,alpha>=1 and 1 or floor(alpha*2048+.5)/2048,red,green,blue)
    return r
end

local function contactLayer(self)
    if self.contactPass==self.pass then return self.contactFrame end
    local g=self.geom
    local f=self.contactFrame
    -- Keep using an existing mask in combat. A newly hot or humid frame
    -- can draw its outer rim until it is safe to anchor a new contact layer.
    if InCombatLockdown and InCombatLockdown() then
        return self.contactGeometry==g and f or nil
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
        local surface=A.runtime.surfaces[self.key]
        if surface and surface.active and surface.art==g.anchor then
            self.contactCutout=self.contactCutout or f:CreateMaskTexture()
            surface:fitContactCutout(self.contactCutout,f)
        end
        f:SetAlpha(self.contactAlpha or 1)
        self.contactGeometry=g
    end
    local artParent=g.anchor:GetParent()
    local strata,level=artParent:GetFrameStrata(),artParent:GetFrameLevel()+1
    if f:GetFrameStrata()~=strata then f:SetFrameStrata(strata) end
    if f:GetFrameLevel()~=level then f:SetFrameLevel(level) end
    self.contactPass=self.pass
    return f
end
local function condensedMetal(self,s,film,fx,strokes,f,family)
    local samples=self.condensateSamples
    if not samples or samples.seed~=s.seed then
        samples={seed=s.seed}
        self.condensateSamples=samples
    end
    local index=0
    for _,stroke in ipairs(strokes) do
        -- Wide, continuous rails retain the grain size of small painted
        -- patches. Their long atlas-masked contact strip supplies the clearance.
        local n=min(40,math.ceil(stroke.w/23))
        local width=stroke.w/n
        for i=1,n do
            index=index+1
            local sample=samples[index]
            if not sample then
                sample={q=A.unit(s.seed,self.salt+index*71),asset="Condensate"..(1+math.floor(A.unit(s.seed,self.salt+index*141)*2))}
                samples[index]=sample
            end
            local q=sample.q
            local amount=self.hasLocalBrushMass and A.brushedSite(s,self.key,"outer","condensation",index) or film
            local threshold=i==1 and 0 or .63*q
            local cover=A.smooth((amount-threshold)/.30)
            if cover>0 then
                local along=((i-.5)/n-.5)*stroke.w
                local nx,ny=stroke.nx,stroke.ny
                local x,y=stroke.x+along*ny,stroke.y-along*nx
                local h=(stroke.h or 2.4)*(f and min(1,self.profile.scale) or self.profile.scale)
                if not f then x,y=x+nx*h*.5,y+ny*h*.5 end
                quad(self,family,index,1,sample.asset,x,y,nx,ny,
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
    if glow<.006 and film<.006 then
        return
    end
    if not self.heatStrokes then
        self.heatStrokes,self.contactStrokes=A.heatStrokes(self.key,self.geom,self.routes)
    end
    local hasContact=#self.contactStrokes>0
    if not self.geom.rotating and not self.hasLocalBrushMass and self.metalPass==self.pass-1
        and self.metalGeometry==self.geom and self.metalFx==fx and self.metalGlow==glow
        and self.metalFilm==film and self.metalSeed==s.seed then
        if hasContact then contactLayer(self) end
        self:retainFamily("heatRim"); self:retainFamily("heatContact")
        self:retainFamily("rimCondensate"); self:retainFamily("condensate")
        self.metalPass=self.pass
        return
    end
    local h=(hasContact and (2.1+1.6*glow) or (3+2.6*glow))*self.profile.scale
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
                    stroke.w,stroke.h*min(1,self.profile.scale),fx*glow*.75,1,.64-.32*glow,.33-.25*glow,false,false,f)
            end
        end
        if film>=.006 then condensedMetal(self,s,film,fx,self.contactStrokes,f,"condensate") end
    else
        if outer and film>=.006 then condensedMetal(self,s,film,fx,self.heatStrokes,nil,"rimCondensate") end
    end
    self.metalGeometry,self.metalFx,self.metalGlow,self.metalFilm,self.metalSeed=self.geom,fx,glow,film,s.seed
    self.metalPass=not self.hasLocalBrushMass and self.pass or nil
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
    w,h=w*self.profile.scale,h*self.profile.scale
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
    if normal>.00001 then h=min(h,(self.profile.reach-rootN-halfNormal)/normal)
    elseif normal<-.00001 then h=min(h,(rootN-halfNormal)/-normal) end
    if room and tangent>.00001 then h=min(h,(room-abs(rootT)-abs(normal)*w*.5)/tangent) end
    if self.profile.scale>1 then w=min(w,h*.67) end
    if h<1.8 or w<1.35 or room and abs(rootT)+abs(normal)*w*.5>room then return end
    x=x+nx*rootN+ny*rootT
    y=y+ny*rootN-nx*rootT
    local alpha=fx*rate^.70*(phase and (.36+.055*billow) or .35)
    return quad(self,family,i,3,"HeatVapor"..variant,x+dx*h*.5,y+dy*h*.5,dx,dy,w,h,alpha,
        .97,.97,1,false,q<.5,nil,nil,seed)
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
    local episode=s.blowSeed or s.seed
    local samples=self.sandStrikeSamples
    if not samples or samples.episode~=episode then
        samples={episode=episode}; self.sandStrikeSamples=samples
    end
    local station=samples[i]
    if not station then
        local seed=A.hash(episode,self.salt+137*i)
        station={seed=seed,q=A.unit(seed,593),phase=A.unit(seed,107),asset="SandStrike"..(1+math.floor(A.unit(seed,271)*2))}
        samples[i]=station
    end
    local seed,q=station.seed,station.q
    local vx,vy=wind,-(.41+.24*q)
    local length=sqrt(vx*vx+vy*vy)
    vx,vy=vx/length,vy/length
    local incidence=-(vx*nx+vy*ny)
    if incidence<.09 then return end
    -- Flow integrates the actual wind strength, so a change of pressure does
    -- not reset a grain halfway through its flight. Each station has its own
    -- phase. The downwind head reaches the metal before the grain rebounds.
    local flight=s.flow*(.89+.31*q)+station.phase
    local phase=reduced and .59 or flight%1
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
    w,h=w*self.profile.scale,h*self.profile.scale
    local normal=nx*vx+ny*vy
    local tangent=ny*vx-nx*vy
    local halfNormal=(abs(normal)*w+abs(tangent)*h)*.5
    local halfTangent=(abs(tangent)*w+abs(normal)*h)*.5
    if room and abs(dx*ny-dy*nx)+halfTangent>room then return end
    local outward=dx*nx+dy*ny
    local adjustment=min(self.profile.reach-halfNormal,max(halfNormal,outward))-outward
    local edgeFade=reduced and .46 or min(1,phase/.12,(1-phase)/.18)
    local r=quad(self,family,i,2,station.asset,x+dx+nx*adjustment,y+dy+ny*adjustment,
        -vy,vx,w,h,fx*density*edgeFade*(.59+.40*amount),1,.97,.89,nil,nil,nil,math.floor(flight),seed)
    if r then r.brushNX,r.brushNY=nx,ny end
end
local function sandstorm(self,s,fx,reduced)
    local amount=s.sandImpact or 0
    if amount<.012 then return end
    -- Reduced motion keeps a cluster at the impact point. Its density follows
    -- the sustained sand load while individual gusts pass.
    if reduced and (s.blow or 0)>.015 then amount=s.blow end
    local air=s.frozenAir or s
    local strength=reduced and (air.blow or 0)>.015 and air.blow or air.sandImpact
    local wind=air.windX
    if abs(wind)<.015 then wind=air.windBearing or 1 end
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
            if visible then sandStrike(self,s,i,x,y,nx,ny,room,wind,strength,density,fx,reduced) end
        end
    end
end

local function siteVapor(self,family,i,site,face,count,width,depth,fx,slide)
    local sources=self.siteVaporSources
    local rows=sources and sources[family]
    local anchor=rows and rows[i]
    if anchor then anchor.epoch=nil end
    if not site.steam or i>count then return end
    local seed=site.steamShape or site.shape
    local u=placement(self,seed,i,count,family,face)
    local x,y,nx,ny,w,clearance=A.edgePoint(self.geom,face,u,width,slide)
    if not x or clearance and depth>clearance then return end
    local room=sectorRoom(self.geom,x,y)
    if not sources then sources={}; self.siteVaporSources=sources end
    if not rows then rows={}; sources[family]=rows end
    if not anchor then anchor={}; rows[i]=anchor end
    anchor.epoch,anchor.site,anchor.seed=self.vaporEpoch,site,seed
    anchor.x,anchor.y,anchor.nx,anchor.ny=x,y,nx,ny
    anchor.width,anchor.depth,anchor.room,anchor.fx=w,depth,room,fx*.88
    self:vapor(family,i,seed,x,y,nx,ny,w,depth,room,nil,site.steam,fx*.88)
end
local function animateSiteVapor(self)
    if not self.siteVaporSources then return end
    for family,rows in pairs(self.siteVaporSources) do
        for i,a in pairs(rows) do
            if a.epoch==self.vaporEpoch and a.site.steam then
                self:vapor(family,i,a.seed,a.x,a.y,a.nx,a.ny,a.width,a.depth,a.room,nil,a.site.steam,a.fx)
            end
        end
    end
end

local function spritePose(self,face,u,width,height,lift,slide,station)
    local scale,reach=self.profile.scale,self.profile.reach
    width,height,lift=width*scale,min(reach,height*scale),lift*scale
    local seam=not self.sectionBounds and A.edgeSeam or nil
    local x,y,nx,ny,w,room
    if station then x,y,nx,ny,w,room=A.flightPoint(self.geom,face,u,width,station,seam)
    else x,y,nx,ny,w,room=A.edgePoint(self.geom,face,u,width,slide,seam) end
    if not x then return end
    if room and room<A.maxOverhang and scale>1 then height=min(height,room) end
    local distance=min(max(0,lift),reach-height)+height*.5
    if self.geom.uiShape=="round" then
        local radius=self.geom.segments[1].r
        local outer=radius+reach
        local far=radius+distance+height*.5
        w=min(w,2*sqrt(max(0,(outer-far)*(outer+far))))
    end
    return x+nx*distance,y+ny*distance,nx,ny,w,height,seam and lift==0
end
local function sprite(self,family,i,layer,asset,face,u,width,height,lift,alpha,red,green,blue,add,flight,seed,slide,station)
    if not (alpha>=firstVisibleOpacity) then return end
    local x,y,nx,ny,w,h,seated=spritePose(self,face,u,width,height,lift,slide,station)
    if x then
        return quad(self,family,i,layer,asset,x,y,nx,ny,w,h,alpha,red,green,blue,add,
            nil,nil,flight,seed,nil,nil,nil,seated)
    end
end

local function prepareRim(g)
    local rim={geom=g}
    for _,face in ipairs({"top","bottom","side"}) do
        local n=slots(g,face,58,8)
        for i=1,n do
            local u=(i-.5)/n
            local _,_,nx,ny=A.edgePoint(g,face,u,1)
            local width=g.groups[face].length/n*1.12
            rim[#rim+1]={family="light"..face,slot=i,face=face,u=u,width=width,nx=nx,ny=ny}
        end
    end
    return rim
end

local function light(self,s,l,fx)
    local rim=self.rimLight
    if not rim or rim.geom~=self.geom then rim=prepareRim(self.geom); self.rimLight=rim end
    if not self.geom.rotating and rim.fx==fx and rim.wet==s.wet and rim.power==l.power
        and rim.x==l.x and rim.y==l.y and rim.red==l.r and rim.green==l.g and rim.blue==l.b then
        self:retainFamily("lighttop"); self:retainFamily("lightbottom"); self:retainFamily("lightside")
        return
    end
    local turned=rim.bearing~=self.bearing
    rim.fx,rim.wet,rim.power,rim.x,rim.y=fx,s.wet,l.power,l.x,l.y
    rim.red,rim.green,rim.blue,rim.bearing=l.r,l.g,l.b,self.bearing
    for _,lamp in ipairs(rim) do
        if turned then lamp.sprite=nil end
        local incident=max(0,lamp.nx*l.x+lamp.ny*l.y)
        local alpha=l.power*(.23+.62*incident)*(1+.3*s.wet)
        alpha=math.floor(min(1,max(0,fx*alpha))*2048+.5)/2048
        if alpha>=.007 then
            if lamp.sprite==nil then
                -- The contour and its blockers stay fixed for this geometry and compass bearing.
                lamp.sprite=sprite(self,lamp.family,lamp.slot,-6,"OverRim",lamp.face,lamp.u,lamp.width,2.4,0,
                    alpha,l.r,l.g,l.b,true) or false
            elseif lamp.sprite then
                shade(self,lamp.family,lamp.sprite,alpha,l.r,l.g,l.b)
            end
        end
    end
end

local function drawCrust(self,i,variant,base,opacity,red,green)
    if not (opacity>=firstVisibleOpacity) then return end
    -- The crust has exactly the base's footprint. Both move and clip together.
    local r=getSprite(self,"bridges",i,-1,false,self.frame)
    setQuad(r,base.x,base.y,base.nx,base.ny,base.w,base.h)
    local asset="OverBridge"..variant
    if r.asset~=asset or r.paletteSeed~=base.paletteSeed then
        loadAsset(self,"bridges",i,r,asset,base.paletteSeed,self.paletteLoop and 0 or nil)
    end
    setUV(r)
    shade(self,"bridges",r,opacity>=1 and 1 or floor(opacity*2048+.5)/2048,red,green,.97)
end

-- Continue a deposit across its own supporting edge. The atlas alpha clips
-- the front to painted metal. A broad cap can touch a label at one corner,
-- so try a shallower apron before giving up that station.
function Overhang:frontDeposit(family,i,patch,asset,depth,width,opacity)
    if not self.coatingFrame or not patch or opacity<firstVisibleOpacity then return end
    local sourceDepth=depth
    depth=depth*self.profile.front
    local nx,ny=patch.nx,patch.ny
    local rootX,rootY=patch.x-nx*patch.h*.5,patch.y-ny*patch.h*.5
    local outside=1.6
    for attempt=1,5 do
        if attempt==3 and self.profile.scale>1 then
            -- Beside labels, a narrower front can still extend across the metal.
            width,depth=width/self.profile.scale,sourceDepth
        end
        if attempt==5 then depth=min(depth,1) end
        local h=depth+outside
        local offset=(outside-depth)*.5
        local x,y=rootX+nx*offset,rootY+ny*offset
        local face=quad(self,family,i,1,asset,x,y,nx,ny,width,h,opacity,
            patch.red,patch.green,patch.blue,false,patch.flip,self.coatingFrame,nil,patch.paletteSeed,nil,nil,nil,"masked")
        if face then
            face.brushShape,face.brushZone=patch.brushShape,patch.brushZone
            return face
        end
        depth=depth*.5
    end
end

local function drawSnowSite(self,s,l,fx,reduced,i,snow,snowFace,snowCount,top)
    local g=self.geom
    local site=s.sites.snow[i]
    local slide=not reduced and site.shedRemaining and A.snowSlide(site) or nil
    local width,depth=7,.8
    if snow>0 then
        local u,v,q=placement(self,site.shape,i,snowCount,"bank",snowFace)
        -- The center of a ledge holds a thin broken dusting. Its large
        -- load-bearing cornices live at the measured shoulders.
        local station=self.placements.bank[i]
        local group=g.groups[snowFace]
        if station.directionU~=u or station.directionGroup~=group or station.directionVersion~=self.geometryVersion then
            local _,_,nx,ny=A.edgePoint(g,snowFace,u,1)
            station.directionX,station.directionY=nx,ny
            station.directionU,station.directionGroup,station.directionVersion=u,group,self.geometryVersion
        end
        local nx,ny=station.directionX,station.directionY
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
        local pack=self.snowPack
        if pack>0 then
            w=w*(1+.90*pack)
            h=min(A.maxOverhang-1,h*(1+1.30*pack))
        end
        if not site.steamShape or site.steamShape==site.shape then width,depth=w,h end
        local r=.78+.20*l.sun+.15*l.dusk
        local gr=.84+.14*l.sun+.025*l.moon
        local cover=fx*min(1,12*m)*min(1,.19+.83*m^.50+.25*pack)
        local patch=sprite(self,"bank",i,-2,"OverBank"..v,snowFace,u,w,h,0,cover,r,gr,.97,nil,nil,site.shape,slide)
        if patch then
            patch.brushShape,patch.sliding=site.shape,site.shedRemaining~=nil
            self:frontDeposit("snowFront",i,patch,"SnowLip"..v,
                1.8+(3.8+3*q)*m*(1+pack),patch.w*.95,cover)
            drawCrust(self,i,v,patch,fx*A.smooth((m-.18)/.56)*(1-.96*s.melt),r,gr)
        end
        local shine=fx*m*l.sun*(.18+.18*s.melt)
        sprite(self,"snowlight",i,2,"OverGlint",snowFace,u,7+7*q,2.2+h*.25,h*.43,shine,1,.92,.72,nil,nil,site.shape,slide)
    end
    siteVapor(self,"snowSteam",i,site,snowFace,snowCount,width,depth,fx,slide)
end

local snowLayers={"bank","bridges","snowlight","snowFront"}
-- A shedding cap is the only settled-site slot which can move between two
-- material publications. Submit (or clear) just that cap and its attached art.
local slideLayers={"bank","bridges","snowlight","snowSteam","snowFront"}
local function clearOldSlot(self,layers,i)
    for _,family in ipairs(layers) do
        local r=self.pool[family] and self.pool[family][i]
        if r and r.shown and r.pass~=self.pass then r.t:Hide(); r.shown=false end
    end
end
local function drawSlides(self,s,l,fx,reduced)
    local g=self.geom
    local top=slots(g,"top",24,A.slots)
    local face=g.groups.snow and "snow" or "top"
    local count=face=="top" and top or slots(g,face,18,A.slots)
    for i=1,count do
        local site=s.sites.snow[i]
        local bank=self.pool.bank and self.pool.bank[i]
        if site.shedRemaining or bank and bank.sliding then
            local snow=self.hasLocalBrushMass and A.brushedSite(s,self.key,"outer","snow",i) or site.mass
            drawSnowSite(self,s,l,fx,reduced,i,snow,face,count,top)
            clearOldSlot(self,slideLayers,i)
            if bank then bank.sliding=site.shedRemaining~=nil end
        end
    end
end

local function settledSnowSamples(self,s,l,fx,loop)
    if s.kind~="snow" or self.geom.rotating or loop then
        self.snowSamples=nil
        return
    end
    local samples=self.snowSamples
    if not samples then samples={}; self.snowSamples=samples end
    local sameStyle=samples.fx==fx and samples.sun==l.sun and samples.dusk==l.dusk
        and samples.moon==l.moon and samples.melt==s.melt
    samples.fx,samples.sun,samples.dusk,samples.moon,samples.melt=fx,l.sun,l.dusk,l.moon,s.melt
    return samples,sameStyle
end

local function retainSnowSite(self,samples,sameStyle,phase,i,site,snow)
    local sample=samples[i]
    if snow<=.12 or snow~=site.mass or site.shedRemaining or site.steam then
        if sample then sample.period=nil; sample.mass=nil end
        return false
    end
    -- Measure cumulative growth since the last actual draw. Stagger stable
    -- deposits across five sampling intervals per second on each edge.
    local period=math.floor(phase+i*.618)
    if sameStyle and sample and sample.mass and sample.shape==site.shape and (snow==sample.mass
        or sample.period==period and abs(snow-sample.mass)<=.001) then
        for _,family in ipairs(snowLayers) do
            local group=self.pool[family]
            local r=group and group[i]
            if r and r.shown then r.pass=self.pass end
        end
        return true
    end
    if not sample then sample={}; samples[i]=sample end
    sample.period,sample.shape,sample.mass=period,site.shape,snow
    return false
end

local function retainSlot(self,layers,i)
    for _,family in ipairs(layers) do
        local group=self.pool[family]
        local r=group and group[i]
        if r and r.shown then r.pass=self.pass end
    end
end
local frostLayers,dustLayers,waterLayers={"ice","rimeFront"},{"silt","dustFront"},{"water","frozenBead","waterlight","waterFront"}
local function stableSite(self,rows,layers,i,style,shape,mass,ice,zone)
    local row=rows[i]
    if not row then row={}; rows[i]=row end
    local reuse=style and row.pass==self.lastSitesPass and row.shape==shape and row.mass==mass
        and row.ice==ice and row.zone==zone
    row.pass=self.pass
    if reuse then retainSlot(self,layers,i); return true end
    row.shape,row.mass,row.ice,row.zone=shape,mass,ice,zone
    return false
end
-- Side overhangs reuse the existing snow sites and shedding clock.
-- Exposed side rails and undersides can carry powder after a long freeze.
local rimSnowLayers={"rimSnow","rimSnowFront"}
local function rimSnow(self,s,fx,reduced,loop,stable,slidesOnly)
    local pack=self.snowPack
    if pack==0 then return end
    local samples=self.siteSamples.rimSnow
    if not samples then samples={}; self.siteSamples.rimSnow=samples end
    local count=math.floor(4*self.profile.density+.5)
    for i=1,count do
        local face=i%2==1 and "side" or "bottom"
        local group=self.geom.groups[face]
        local site=s.sites.snow[i]
        local mass=self.hasLocalBrushMass and A.brushedSite(s,self.key,"outer","snow",i) or site.mass
        local release=not reduced and site.shedRemaining or nil
        local old=self.pool.rimSnow and self.pool.rimSnow[i]
        local moving=release or old and old.sliding
        if group and group[1] and mass>.025 and (not slidesOnly or moving) and
            (slidesOnly or not stableSite(self,samples,rimSnowLayers,i,stable,site.shape,mass,release)) then
            local u,v,q=placement(self,site.shape,i,count,"rimSnow",face)
            local x,y,nx,ny,w=A.edgePoint(self.geom,face,u,(5+(10+9*q)*mass)*self.profile.scale)
            local h=(1+(2+5*q)*mass*pack)*self.profile.scale
            local offset=h*.5
            x,y=x+nx*offset,y+ny*offset
            local fall=0
            if release then
                local slide=abs(A.snowSlide(site))/8
                fall=13*slide
            end
            -- A side release falls in screen space. Check the swept box so
            -- a particle cannot reappear below an intervening label.
            local clear=fall==0 or clearQuad(self,x,y-fall*.5,0,-1,
                abs(ny)*w+abs(nx)*h,abs(nx)*w+abs(ny)*h+fall)
            if clear then
                local row=quad(self,"rimSnow",i,-2,"OverBank"..v,x,y-fall,nx,ny,w,h,
                    fx*pack*min(1,2.4*mass),.94,.96,1,nil,nil,nil,nil,site.shape)
                if row then
                    row.brushShape,row.sliding=site.shape,release~=nil
                    if fall<1 then
                        self:frontDeposit("rimSnowFront",i,row,"SnowLip"..v,2+4*mass*pack,w,row.alpha*(1-fall))
                    end
                end
            end
        end
        if slidesOnly and moving then
            clearOldSlot(self,rimSnowLayers,i)
            if old then old.sliding=release~=nil end
        end
    end
end

local function drawFrostShards(self,s,fx)
    local count=slots(self.geom,"all",33,A.slots)
    local scale=self.profile.scale
    for i=1,count do
        local site=s.sites.frost[i]
        if site.shardAge then
            local seed,m=site.shardShape,site.shardMass
            local u,_,q=placement(self,seed,i,count,"ice","all")
            local x,y,nx,ny,w,h,seated=spritePose(self,"all",u,4+19*m,2+9*m,0)
            if x then
                if seated then x,y=seatQuad(self,x,y,nx,ny,w,h)
                elseif not clearQuad(self,x,y,nx,ny,w,h) then x=nil end
            end
            if x then
                local p=site.shardAge/A.frostFlight
                local fall=(.2*p+.8*p*p)*min(15*scale,self.profile.reach-h)
                for j=1,2 do
                    local side=j==1 and -1 or 1
                    local rootX,rootY=x+side*.20*w*ny,y-side*.20*w*nx
                    local dx=(side*(1.3+q)+nx*1.6)*scale*p
                    local width,height=w*(j==1 and .39 or .29),h*.76
                    -- Sweep the entire path so fragments disappear on contact
                    -- with an intervening label, border, or minimap sector.
                    local sweepW=abs(ny)*width+abs(nx)*height+abs(dx)
                    local sweepH=abs(nx)*width+abs(ny)*height+fall
                    if clearQuad(self,rootX+dx*.5,rootY-fall*.5,0,-1,sweepW,sweepH) then
                        quad(self,"frostShard",2*i-2+j,1,"OverRime1",rootX+dx,rootY-fall,nx,ny,
                            width,height,fx*(.55+.45*m)*(1-p*p),.83,.96,1,nil,side<0,nil,nil,seed)
                    end
                end
            end
        end
    end
end

local pockets={
    {material="snow",family="snowPocket",front="snowPocketFront",asset="OverBank",
        width=27,height=10,red=.91,green=.96,blue=1},
    {material="dust",family="sandPocket",front="sandPocketFront",asset="SandDrift",
        width=32,height=12,red=1,green=.94,blue=.79},
    {material="wet",family="rainPocket",front="rainPocketFront",asset="FlowPuddle",
        width=22,height=4.5,red=.85,green=.94,blue=1},
}
local function ledgePockets(self,s)
    local face=self.geom.groups.snow and "snow" or "top"
    local group=self.geom.groups[face]
    if not group or not group[1] then return end
    local count=slots(self.geom,face,44,self.profile.pockets)
    for _,p in ipairs(pockets) do
        local samples=self.siteSamples[p.family]
        if not samples then samples={}; self.siteSamples[p.family]=samples end
        for i=1,count do
            local site=s.sites[p.material][i]
            local mass=self.hasLocalBrushMass and A.brushedSite(s,self.key,"outer",p.material,i) or site.mass
            local load=floor(min(1,max(0,(mass-.08)/.72))*64+.5)
            local old=samples[i]
            if old and old.pass==self.lastSitesPass and old.shape==site.shape and old.load==load and not self.geom.rotating then
                local body,front=old.body,old.front
                if body and body.shown then body.pass=self.pass end
                if front and front.shown then front.pass=self.pass end
            elseif load>0 then
                if not old then old={}; samples[i]=old end
                old.shape,old.load,old.front=site.shape,load,nil
                local u,v,q=placement(self,site.shape,i,4,p.family,face)
                local fill=A.smooth(load/64)
                local width=min(group.length/count*.8,(4+p.width*fill)*(.76+.35*q))
                local height=.8+p.height*fill
                local asset=p.asset..(1+v%2)
                local body=sprite(self,p.family,i,-2,asset,face,u,width,height,0,
                    .88*min(1,load*(3.6/64)),p.red,p.green,p.blue,nil,nil,site.shape)
                old.body=body
                if body then
                    body.brushShape=site.shape
                    old.front=self:frontDeposit(p.front,i,body,asset,1+height*.48,body.w,body.alpha)
                end
            elseif old then
                old.body,old.front,old.load=nil,nil,0
            end
            if old then old.pass=self.pass end
        end
    end
end

local function deposits(self,s,l,fx,reduced,loop)
    local cache=self.siteSamples
    if not cache then cache={snow={},frost={},dust={},wet={}}; self.siteSamples=cache end
    -- Quantize only the visual age. Resting banks share this cache key.
    self.snowPack=floor((s.snowPack or 0)*32+.5)/32
    local samePack=cache.pack==self.snowPack
    cache.pack=self.snowPack
    local stable=not self.geom.rotating and cache.fx==fx and cache.loop==loop
    local snowStyle=stable and samePack and cache.sun==l.sun and cache.dusk==l.dusk and cache.moon==l.moon and cache.melt==s.melt
    local wetStyle=stable and cache.sun==l.sun and cache.dusk==l.dusk and cache.moon==l.moon and cache.film==s.film
    cache.fx,cache.loop,cache.sun,cache.dusk,cache.moon,cache.melt,cache.film=fx,loop,l.sun,l.dusk,l.moon,s.melt,s.film
    local g=self.geom
    local top=slots(g,"top",24,A.slots)
    local snowFace=g.groups.snow and "snow" or "top"
    local snowCount=snowFace=="top" and top or slots(g,snowFace,18,A.slots)
    local samples,sameStyle=settledSnowSamples(self,s,l,fx,loop)
    local phase=samples and (self.brushClock*5+(self.salt%41)/41)
    for i=1,snowCount do
        local site=s.sites.snow[i]
        local snow=self.hasLocalBrushMass and A.brushedSite(s,self.key,"outer","snow",i) or site.mass
        local retained=samples and retainSnowSite(self,samples,sameStyle and samePack,phase,i,site,snow)
        if not samples and snow>0 and not site.steam and not site.shedRemaining then
            retained=stableSite(self,cache.snow,snowLayers,i,snowStyle,site.shape,snow)
        end
        if not retained and (snow>0 or site.steam) then
            drawSnowSite(self,s,l,fx,reduced,i,snow,snowFace,snowCount,top)
        end
    end
    rimSnow(self,s,fx,reduced,loop,stable and samePack)
    ledgePockets(self,s)
    local all=slots(g,"all",33,A.slots)
    for i=1,all do
        local ice=s.sites.frost[i]
        if ice.mass>0 and not stableSite(self,cache.frost,frostLayers,i,stable,ice.shape,ice.mass) then
            local u,v=placement(self,ice.shape,i,all,"ice","all")
            local m=ice.mass
            local patch=sprite(self,"ice",i,0,"OverRime"..v,"all",u,4+19*m,2+9*m,0,fx*m^.63*.9,.77,.94,1,nil,nil,ice.shape)
            if patch then self:frontDeposit("rimeFront",i,patch,patch.asset,1+3*m,patch.w,.70*patch.alpha) end
        end
        local iceMass=ice.steamShape and ice.steamShape~=ice.shape and 0 or ice.mass
        siteVapor(self,"frostSteam",i,ice,"all",all,4+19*iceMass,2+9*iceMass,fx)
        local grit=s.sites.dust[i]
        local dust=self.hasLocalBrushMass and A.brushedSite(s,self.key,"outer","dust",i) or grit.mass
        if dust>0 and not stableSite(self,cache.dust,dustLayers,i,stable,grit.shape,dust) then
            local u,_,q=placement(self,grit.shape,i,all,"silt","all")
            local patch=sprite(self,"silt",i,-4,"OverGrain","all",u,12+32*dust,2+6*q,0,
                fx*dust^.6*.93,1,.94,.77,nil,nil,grit.shape)
            if patch then
                patch.brushShape=grit.shape
                self:frontDeposit("dustFront",i,patch,"OverGrain",1.4+3*dust,patch.w,.78*patch.alpha)
            end
        end
        local wet=s.sites.wet[i]
        local liquid=self.hasLocalBrushMass and A.brushedSite(s,self.key,"outer","wet",i) or wet.mass
        local glaze=self.hasLocalBrushMass and A.brushedSite(s,self.key,"outer","glaze",i) or wet.ice or 0
        local volume=liquid+glaze
        local width,depth=3,1.3
        if volume>0 and (wet.steam or not stableSite(self,cache.wet,waterLayers,i,wetStyle,wet.shape,liquid,glaze,wet.zone)) then
            local face=wet.zone=="top" and "top" or "all"
            local n=face=="top" and top or all
            if i<=n then
                local u,_,q=placement(self,wet.shape,i,n,"water",face)
                local m=volume
                local frozen=glaze/m
                local w,h=3+(7+6*q)*m,1.3+3.1*m
                if (not wet.steamShape or wet.steamShape==wet.shape)
                    and (not wet.steamZone or wet.steamZone==wet.zone) then width,depth=w,h end
                local patch=sprite(self,"water",i,0,"OverBead",face,u,w,h,0,
                    fx*(s.film or 1)*m^.48*(1-.32*frozen),.78+.20*l.sun,.91,1)
                if patch then
                    patch.brushShape,patch.brushZone=wet.shape,wet.zone
                    self:frontDeposit("waterFront",i,patch,"OverBead",1.4+3.5*m,patch.w,.76*patch.alpha)
                end
                sprite(self,"frozenBead",i,1,"FlowLens"..(i%2+1),face,u,w,h,0,
                    fx*frozen*m^.48,.85,.96,1)
                sprite(self,"waterlight",i,2,"OverGlint",face,u,5+(7+6*q)*m,2+3.1*m,.6,
                    fx*m^.6*(1-.72*frozen)*(.09+.42*l.sun+.21*l.dusk+.16*l.moon),1,.86+.13*l.moon,.66+.34*l.moon,nil,nil,wet.shape)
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
            local density=self.profile.density
            local n=min(math.floor((seg.face=="side" and 10 or 24)*density+.5),max(1,math.floor(seg.len*density/17+.5)))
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

local function meltingCap(self,s,i)
    if s.melt<=.012 then return end
    local site=s.sites.snow[i]
    if site.mass>0 and (not self.hasLocalBrushMass or A.brushedSite(s,self.key,"outer","snow",i)>0) then
        return site.shape
    end
end
local function rainOutlets(self,s,l,fx,reduced,loop)
    if max(s.rain,s.melt)<.012 then return end
    self.rainStations=self.rainStations or measureRainStations(self)
    local seed=s.rainSeed or s.seed
    for i,station in ipairs(self.rainStations) do
        local site=station.site
        local wet=self.hasLocalBrushMass and A.brushedSite(s,self.key,"outer","wet",site) or s.sites.wet[site].mass
        -- Melt from a snow site has its own drip below the deposit.
        local melt=(s.melt<=.012 or not meltingCap(self,s,site)) and s.melt*wet or 0
        local supply=max(s.rain*(.34+.66*wet),melt)
        if station.seed~=seed then
            station.seed=seed
            station.q=A.unit(seed,self.salt+83*i)
            station.phase=A.unit(seed,self.salt+197*i)
        end
        local q=station.q
        local density=A.smooth((supply-.52*q)/.28)
        local nx,ny=station.nx,station.ny
        if density>0 and (station.open==nil or self.geom.rotating) then
            station.open=clearQuad(self,station.x+nx,station.y+ny,nx,ny,3,2)
        end
        if density>0 and station.open then
            local phase=station.phase
            local speed=loop and (1+i%3) or (.56+.92*q)
            local flight=(reduced and 0 or s.flow*speed)+phase
            local p=reduced and .31+.22*phase or flight%1
            local pinch=.48+.19*q
            local fill=A.smooth(p/pinch)
            local release=max(0,(p-pinch)/(1-pinch))
            local w=(1.4+(1.6+1.75*q)*fill)*(1-.20*release)
            local h=(1.3+(3.8+3.1*phase)*fill)*(1-.34*release)
            w,h=w*self.profile.scale,h*self.profile.scale
            -- The bulb hangs and falls vertically, including where the
            -- underlying rim curves or runs sideways. Project its whole
            -- footprint and fall onto the measured normal and tangent.
            local halfNormal=(abs(nx)*w+abs(ny)*h)*.5
            local halfTangent=(abs(ny)*w+abs(nx)*h)*.5
            local root=halfNormal+.12+abs(nx)*release*1.1
            local travel=min((11+6*q)*self.profile.scale,self.profile.reach-root-sqrt(w*w+h*h)*.5)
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

-- Placement and clipping primitives used by the snowfall module.
Overhang.effectSlots=slots
Overhang.effectPlacement=placement
Overhang.effectSprite=sprite
Overhang.effectQuad=quad

local function precipitation(self,s,l,fx,reduced,loop)
    local g=self.geom
    local density=self.profile.density
    local n=slots(g,"top",19/density,math.floor(12*density+.5))
    if s.rain<=0 and s.melt<=0 then return end
    local rainCount=s.rain<=0 and 0 or n
    for i=1,rainCount do
        local fresh=A.smooth(s.rain*(rainCount+1)-(i-1)*.90)
        if i<=rainCount and fresh>0 then
            local u,_,q=placement(self,s.rainSeed or s.seed,i,rainCount,"incoming")
            local flight=s.flow*(loop and 2 or (1.03+.49*q))+q
            local p=reduced and q or flight%1
            sprite(self,"incoming",i,1,"OverDrop","top",u+.016*(1-p)*(s.frozenAir or s).windX,1.2+1.4*q,3.8+3.8*q,(1-p)*11,
                fx*fresh*(reduced and .42 or sin(pi*p)*.80),.75,.88,1,nil,math.floor(flight),s.rainSeed or s.seed)
        end
    end
    rainOutlets(self,s,l,fx,reduced,loop)
    if s.melt<=.012 then return end
    local bottom=slots(g,"bottom",27,A.slots)
    for i=1,bottom do
        local wet=self.hasLocalBrushMass and A.brushedSite(s,self.key,"outer","wet",i) or s.sites.wet[i].mass
        local cap=meltingCap(self,s,i)
        local density=cap and min(1,s.melt*min(1,wet*5)*2.7) or 0
        if density>0 then
            local seed=cap
            local u,_,q=placement(self,seed,i,bottom,"drips")
            local flight=s.flow*(loop and (1+i%2) or (.44+.48*q))+q
            local p=reduced and (.33+.15*q) or flight%1
            local fill=A.smooth(p/.55)
            local detached=max(0,(p-.58)/.42)
            local lift=(10+4*q)*detached^2
            local alpha=min(1,p/.12, (1-p)/.17)
            local w=(1.8+3.9*fill)*(1-.26*detached)
            local h=(1.4+8.0*fill)*(1-.48*detached)
            sprite(self,"drips",i,1,"OverDrop","bottom",u+.011*(s.frozenAir or s).windX*detached,w,h,lift,
                fx*density*alpha*(.87+.13*l.sun),.81+.16*l.sun,.94,1,nil,math.floor(flight),seed)
        end
    end
end

local function sky(self,s,l,fx,reduced,loop,clock,blitz,plan)
    local mist=(not plan or plan.haze) and s.mist>0
    local sand=(not plan or plan.air) and s.blow>0
    local density=self.profile.density
    local n=(mist or sand) and slots(self.geom,"all",58/density,math.floor(6*density+.5)) or 0
    for i=1,n do
        local u,_,q=placement(self,s.mistSeed or s.seed,i,n,"mist")
        if mist then
            local wave=reduced and 0 or sin((loop and 2*pi*s.flow or .53*s.flow)+2*pi*q)
            sprite(self,"mist",i,-5,"OverMist","all",u+.014*wave,34+32*q,8+7*q,1+.8*wave,
                fx*s.mist*(.78+.12*wave),.76+.18*s.blow,.84-.14*s.blow,.94-.36*s.blow)
        end
        local dust=sand and A.smooth(s.blow*(n+1)-(i-1)) or 0
        if dust>0 then
            local flight=s.flow*(.5+.26*q)+q
            local p=reduced and q or flight%1
            sprite(self,"sand",i,1,"OverGrain","all",u+.039*(p-.5)*(s.frozenAir or s).windX,13+17*q,4+6*q,1+2*p,
                fx*dust*(reduced and .6 or sin(pi*p)^2),1,.83,.62,nil,math.floor(flight),s.blowSeed or s.seed)
        end
    end
    local top=0
    if (not plan or plan.light) and l.moon>0 then
        if not self.geom.rotating and self.starGeometry==self.geometryVersion and self.starSeed==s.seed
            and self.starFx==fx and self.starMoon==l.moon and self.starMist==s.mist and self.starFall==s.fall then
            self:retainFamily("stars")
        else
            top=slots(self.geom,"top",40/density,math.floor(4*density+.5))
            self.starGeometry,self.starSeed,self.starFx=self.geometryVersion,s.seed,fx
            self.starMoon,self.starMist,self.starFall=l.moon,s.mist,s.fall
        end
    elseif not plan or plan.light then self.starGeometry=nil end
    for i=1,top do
        local u,_,q=placement(self,s.seed+17,i,top,"stars")
        sprite(self,"stars",i,2,"OverGlint","top",u,3+3*q,3+q,1.8+3.2*q,
            fx*l.moon*(.25+.16*q)*(1-.94*s.fall)*(1-.72*s.mist),.70,.83,1)
    end
    if (not plan or plan.flash) and blitz and not reduced and s.kind=="storm" then
        local p=(clock+A.unit(s.seed,17)*13)%11.3
        if p<.45 then
            sprite(self,"flash",1,3,"OverGlint","top",.38,29,8,.3,fx*.55*s.charge*sin(pi*p/.45)^2,.82,.91,1,true)
        end
    end
end

local reflections={"stars","waterlight","snowlight","driftGlint","heatRim","heatContact"}
local function reflect(self)
    for i=1,#reflections do
        local group=self.visibleGroups[reflections[i]]
        if group then
            for _,r in pairs(group) do
                if r.shown then
                    local step=self.shineStep
                    if r.heatShimmer then step=self.heatStep end
                    local alpha=max(15/2048,A.shineAlpha(r.shineBase,step,r.shineOffset,2048,r.heatShimmer))
                    if alpha~=r.alpha then r.t:SetAlpha(alpha); r.alpha=alpha end
                end
            end
        end
    end
end
function Overhang:draw(s,l,db,clock,loop,visibilityChecked,plan)
    if not visibilityChecked and not self:sourceVisible() then self:hide(); return end
    local tier=db.effekt or 2
    local tierChanged=self.effectTier~=tier
    if tierChanged then
        if self.snowfallInstance then A.releaseSnowfall(self) end
        local profile=A.effectProfiles[tier]
        if profile.reach~=self.profile.reach then
            self.sectionBounds=sectionBounds(self.geom,profile.reach)
            A.measureDepositShelves(self.routes,self.geom,profile.reach)
        end
        self.effectTier,self.profile=tier,profile
        self.rainStations,self.rimLight=nil,nil
        self.geometryVersion=(self.geometryVersion or 0)+1
        plan=nil
    end
    if plan and plan.reflectionsOnly and self.drawnState==s and not self.geom.rotating then
        if plan.shimmer then
            self.shineStep,self.heatStep=plan.shineStep,plan.heatMoving and plan.shineStep or nil
            reflect(self)
        end
        self.brushClock=clock
        if A.hasRegisteredEdgeEffects then A.publishEdgeEffects(self,s,db,clock,loop,GetTime()) end
        return
    end
    self.bearing=nil
    if self.geom.rotating then
        local ok,angle=pcall(GetPlayerFacing)
        if not ok or not A.finite(angle) then suspendCompass(self); return end
        self.compassUnavailable=nil
        self.bearing=math.deg(angle)
    end
    if self.drawnState~=s or db.reduced and self.brushSpraying then self:clearBrush() end
    -- Rebinding or hiding an edge clears drawnState, including changes to occlusion.
    if tierChanged or self.drawnState~=s then
        self.snowSamples,self.siteSamples,self.starGeometry,self.metalPass=nil,nil,nil,nil
    end
    if tierChanged or self.drawnState~=s or self.compassDirty then
        self.presentationVersion=(self.presentationVersion or 0)+1
        plan=nil
    end
    self.brushClock,self.drawnState=clock,s
    self.paletteLoop,self.paletteSeed=loop,s.seed
    self.hasLocalBrushMass=s.brush and A.hasBrushedSites(s,self.key,"outer")
    self.pass=self.pass+1
    self.compassDirty=nil
    self.exactFrost=loop or self.geom.rotating
    local fx=1
    if not plan or plan.vapor then self.vaporFlow=not db.reduced and s.flow or nil end
    if not plan or plan.shimmer then
        self.shineStep=not db.reduced and (plan and plan.shineStep or A.shineStep(clock)) or nil
        self.heatStep=(plan and plan.heatMoving or not plan and s.wet+(s.steam or 0)>.004) and self.shineStep or nil
    end
    if not plan or plan.sites or plan.terrain then
        local face
        local surface=A.runtime.surfaces[self.key]
        if not self.geom.uiShape and not self.geom.standby and self.geom.anchorAtlas
            and (self.key=="player" or self.key=="target" or self.key=="actionbar"
                or surface and surface.active and surface.art==self.geom.anchor)
            and (s.snow>0 or s.frost>0 or s.wet>0 or s.ice>0 or s.dust>0) then
            face=contactLayer(self)
        end
        if face~=self.coatingFrame then
            self.siteSamples,self.snowSamples=nil,nil
            self.coatingFrame=face
            plan=nil
        end
    end
    if not plan or plan.light then light(self,s,l,fx) end
    if not plan or plan.metal then surfaceMetal(self,s,fx) end
    if not plan or plan.sites then
        self.vaporEpoch=(self.vaporEpoch or 0)+1
        deposits(self,s,l,fx,db.reduced,loop)
        self.lastSitesPass=self.pass
    elseif plan.snowSlide then
        drawSlides(self,s,l,fx,db.reduced)
        rimSnow(self,s,fx,db.reduced,loop,false,true)
    end
    if (not plan or plan.frostShards) and s.frostShards and not db.reduced then
        drawFrostShards(self,s,fx)
    end
    if plan and plan.siteVapor and not plan.sites then animateSiteVapor(self) end
    if not plan or plan.terrain then self.terrainPass=self.pass end
    if not plan or plan.terrain or plan.pendant or plan.transit or plan.vapor then
        A.drawRunoff(self,s,l,fx,db.reduced,loop,quad,plan)
    end
    if not plan or plan.air then
        if (s.sandImpact or 0)>.012 then sandstorm(self,s,fx,db.reduced) end
        if s.fall>0 or self.snowfallInstance then A.drawEdgeSnowfall(self,s,db,fx,loop,clock) end
        if s.rain>0 or s.melt>0 then precipitation(self,s,l,fx,db.reduced,loop) end
    end
    if (not plan or plan.air or plan.eddy) and s.blow>0 and A.drawSandWind then A.drawSandWind(self,s,fx,db.reduced,quad,plan) end
    sky(self,s,l,fx,db.reduced,loop,clock,db.blitz,plan)
    if not plan or plan.shimmer then reflect(self) end
    if self.brushUntil and (not plan or plan.brush) then self:drawBrush(clock,fx,quad) end
    if A.hasRegisteredEdgeEffects then A.publishEdgeEffects(self,s,db,clock,loop,GetTime()) end
    for family,group in pairs(self.visibleGroups) do
        local owner=A.renderFamilies.edge[family]
        if (not plan or not owner or plan[owner.key]) and self.retained[family]~=self.pass and (family~="flakes" or not self.snowfallInstance) and not (self.effectFamilies and self.effectFamilies[family]) then
            local visible=false
            for _,r in pairs(group) do
                if r.shown then
                    if r.pass==self.pass or r.terrainOwner and r.terrainOwner.retainedTerrain==self.pass then
                        r.pass=self.pass
                        visible=true
                    else r.t:Hide(); r.shown=false end
                end
            end
            if not visible then self.visibleGroups[family]=nil end
        end
    end
    if self.contactFrame then
        local g=self.visibleGroups
        local visible=g.heatContact or g.condensate or g.snowFront or g.rimSnowFront
            or g.snowPocketFront or g.sandPocketFront or g.rainPocketFront
            or g.rimeFront or g.dustFront or g.waterFront or g.frozenLipFront
        if visible and not self.contactFrame:IsShown() then self.contactFrame:Show()
        elseif not visible and self.contactFrame:IsShown() then self.contactFrame:Hide() end
    end
    if not self.frame:IsShown() then self.frame:Show() end
end
