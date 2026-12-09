local addonName, A = ...
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local sin,cos,pi=math.sin,math.cos,math.pi
local max,min,abs,floor=math.max,math.min,math.abs,math.floor
local Surface={}
Surface.__index=Surface
local directions={"LightEast","LightWest","LightNorth","LightSouth"}
local texturePaths={}
for _,name in ipairs({"LightEast","LightWest","LightNorth","LightSouth","Haze","Trail","Gleam","Star"}) do
    texturePaths[name]=media..name..".tga"
end
local function variants(prefix,count)
    local names={}
    for i=1,count do
        local name=prefix..i
        names[i],texturePaths[name]=name,media..name..".tga"
    end
    return names
end
local silt,powder,beads=variants("Silt",3),variants("Powder",3),variants("Beads",3)
local iceAssets,crust,condensate=variants("Ice",3),variants("Crust",3),variants("Condensate",2)
local trails={"Trail","Trail","Trail"}

local SIN_PI_SQ={}
local envelopeSteps=512
for i=0,envelopeSteps do SIN_PI_SQ[i]=sin(pi*i/envelopeSteps)^2 end
local function envelope(u)
    -- Moving phases wrap below one and a flash ends before its final sample.
    local at=u*envelopeSteps
    local i=floor(at)
    local first=SIN_PI_SQ[i]
    return first+(SIN_PI_SQ[i+1]-first)*(at-i)
end

local function region(self,sub,wide,blend)
    local layer=self.layers[sub]
    if not layer then
        layer={sub=sub,allocated=0}
        self.layers[sub]=layer
    end
    local row={surface=self,layer=layer,index=#layer+1,wide=wide,blend=blend,alpha=0}
    layer[row.index]=row
    return row
end

local function acquire(r)
    local self,layer=r.surface,r.layer
    local f=self.frame
    -- Keep creation order within each sublevel when effects appear out of order.
    for i=layer.allocated+1,r.index do
        local row=layer[i]
        local t=f:CreateTexture(nil,"ARTWORK",nil,layer.sub)
        t:Hide()
        t:SetBlendMode(row.blend or "BLEND")
        t:AddMaskTexture(self.nativeMask)
        t:AddMaskTexture(self.cutout)
        if self.guarded then
            t:AddMaskTexture(row.wide and self.wideMasked and self.wideGuard or self.guard)
        end
        if row.wide then
            t:SetAllPoints(f)
            self.wideTextures[t]=true
        end
        self.textures[#self.textures+1]=t
        row.texture=t
    end
    if A.countBenchmark then A.countBenchmark("New textures",r.index-layer.allocated) end
    layer.allocated=r.index
    return r.texture
end

local widgetEpsilon=.05
local function paint(r,asset,alpha,red,green,blue,x,y,size,angle,height)
    local self=r.surface
    local move,resize
    if x and alpha>=.004 then
        local h,oldH=height or size,r.height or r.size
        if self.drawLoop or self.resetPose or r.alpha==0 then
            -- Every sampling rate must reproduce the same pose at the loop seam.
            move=x~=r.x or y~=r.y
            resize=size~=r.size or h~=oldH
        else
            move=not r.x or abs(x-r.x)>widgetEpsilon or abs(y-r.y)>widgetEpsilon
            resize=not r.size or abs(size-r.size)>widgetEpsilon or abs(h-oldH)>widgetEpsilon
        end
        local clip=self.map and not r.wide and self.clip
        if clip then
            if r.inkAngle~=angle then r.tx,r.ty=cos(angle),sin(angle); r.inkAngle=angle end
            local nx,ny=-r.ty,r.tx
            if not A.edgeClear(clip,x,y,nx,ny,size*.5,h*.5) then
                -- At crowded map buttons, retain the classic footprint if the enlarged one is blocked.
                local scale=self.profile.scale
                if scale>1 and A.edgeClear(clip,x,y,nx,ny,size*.5/scale,h*.5/scale) then
                    size,h=size/scale,h/scale
                    height=h
                    resize=size~=r.size or h~=oldH
                    move=x~=r.x or y~=r.y
                else alpha=0 end
            elseif not move and (x~=r.x or y~=r.y) or not resize and (size~=r.size or h~=oldH) then
                -- A new obstacle or rotation can make the retained subpixel pose unsafe.
                -- Use the already checked destination immediately in that case.
                if not A.edgeClear(clip,move and x or r.x,move and y or r.y,nx,ny,
                    (resize and size or r.size)*.5,(resize and h or oldH)*.5) then
                    move,resize=x~=r.x or y~=r.y,size~=r.size or h~=oldH
                end
            end
        end
    end
    alpha=math.floor(min(1,max(0,alpha))*4096+.5)/4096
    if r.shineOffset then
        r.shineBase=alpha
        if alpha>=.004 then
            local step=self.shineStep
            if r.heatShimmer then step=self.heatStep end
            alpha=max(.004,A.shineAlpha(alpha,step,r.shineOffset,4096,r.heatShimmer))
        end
    end
    if alpha<.004 then
        if r.alpha>0 then r.texture:Hide(); r.alpha=0 end
        return
    end
    local t=r.texture or acquire(r)
    local g=r.artGroup
    if r.asset~=asset or r.paletteGroup~=g or g and (r.paletteSeed~=(r.seed or self.paletteSeed) or r.paletteCycle~=r.artCycle) then
        local path=texturePaths[asset]
        if g then
            path=A.weatherTexture(r,g,r.seed or self.paletteSeed,self.salt+(r.artSlot or r.index),r.artCycle)
        else
            r.paletteGroup,r.paletteMask,r.palettePath=nil,nil,nil
        end
        r.asset=asset
        if r.appliedTexture~=path then
            t:SetTexture(path); r.appliedTexture=path
            if A.countBenchmark then A.countBenchmark("Effect texture assignments") end
        end
    end
    if x then
        if move then
            t:SetPoint("CENTER",self.frame,"CENTER",x,y); r.x,r.y=x,y
            if A.countBenchmark then A.countBenchmark("SetPoint") end
        end
        if resize then
            t:SetSize(size,height or size); r.size,r.height=size,height
            if A.countBenchmark then A.countBenchmark("SetSize") end
        end
        if angle~=r.angle then t:SetRotation(angle); r.angle=angle end
    end
    if r.r~=red or r.g~=green or r.b~=blue then
        t:SetVertexColor(red,green,blue); r.r,r.g,r.b=red,green,blue
    end
    if r.alpha==0 then t:Show() end
    if alpha~=r.alpha then
        t:SetAlpha(alpha)
        r.alpha=alpha
    end
end

function A.newSurface(key)
    return setmetatable({key=key,map=key=="minimap",salt=key=="minimap" and 503 or 1777},Surface)
end
function Surface:clearBrush()
    if self.swats then
        for row in pairs(self.swats) do self.swats[row]=false end
        self.swats,self.swatCount,self.drawnState=nil,0,nil
    end
end
function Surface:hide()
    self.visibilityTick=nil
    if self.frame and self.frame:IsShown() then self.frame:Hide() end
    self:clearBrush()
    self.drawnState=nil
    self.active=false
end
local families={"wet","snow","lighting","heat","condensation","crust","haze","drops","flakes","grains","glints","stars","flash"}
local function group(self,n,sub,blend,swattable,artGroup,rows)
    rows=rows or {}
    for i=#rows+1,n do
        local row=region(self,sub,false,blend)
        row.artGroup,row.artSlot=artGroup,i
        if swattable then
            row.swatRecord={seed=false,cycle=false,at=false}
            self.swatRows[row]=false
        end
        rows[i]=row
    end
    return rows
end
function Surface:allocate(host)
    local f=CreateFrame("Frame",nil,host)
    f:Hide(); f:EnableMouse(false); f:EnableMouseWheel(false)
    self.frame=f
    A.ownedFrames[f]=true
    self.textures={}
    self.wideTextures={}
    self.layers={}
    self.swatRows={}
    self.swatCount=0
    self.familyInputs={reset=true}
    for _,key in ipairs(families) do
        self.familyInputs[key]={false,false,false,false,false,false,false}
    end
    self.nativeMask=f:CreateMaskTexture()
    self.nativeMask:SetAllPoints(f)
    self.cutout=f:CreateMaskTexture()
    self.cutout:SetTexture(media..(self.map and "MapMask" or "HeaderMask")..".tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    self.cutout:SetAllPoints(f)
    self.lights={}
    for i=1,4 do
        self.lights[i]=region(self,-6,true)
    end
    self.heatPatina=region(self,-5,true)
    self.heatHighlight=region(self,-5,true)
    local art=A.weatherPalettes
    self.heatPatina.artGroup,self.heatHighlight.artGroup=art.heatPatina,art.heatPatina
    self.heatHighlight.shineOffset,self.heatHighlight.heatShimmer=self.salt%128,true
    self.dust=group(self,A.slots,-4,nil,nil,art.dust)
    self.condensate=group(self,A.slots,-3)
    self.wet=group(self,A.slots,-3)
    self.glaze=group(self,A.slots,-2)
    self.snow=group(self,A.slots,-2,nil,nil,art.powder)
    self.crust=group(self,A.slots,-2,nil,nil,art.crust)
    self.frost=group(self,A.slots,-1,nil,nil,art.frost)
    self.haze=group(self,3,0)
    self.drops=group(self,10,1,nil,true)
    self.flakes=group(self,8,1,nil,true,art.flakes)
    self.grains=group(self,6,1,nil,true,art.dust)
    self.glints=group(self,5,2,nil,nil,art.glints)
    self.stars=group(self,5,2)
    self.flash=group(self,1,3,"ADD",nil,art.flash)[1]
end
-- The cutout and compass guard share one normalized drawing. Fit both to
-- the painted rim, while the Blizzard alpha mask stays on the full atlas.
local function fitRingMask(self,mask)
    mask:ClearAllPoints()
    mask:SetSize(self.ringWidth,self.ringHeight)
    mask:SetPoint("CENTER",self.frame,"CENTER",0,self.ringY+.012*self.ringHeight)
end
-- Foreground lips use the same content cutout as deposits within the
-- native minimap and objective header. The outer half stays on the edge layer.
function Surface:fitContactCutout(mask,frame)
    mask:SetTexture(media..(self.map and "MapMask" or "HeaderMask")..".tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    if self.map then fitRingMask(self,mask) else mask:SetAllPoints(frame) end
end
local function newGuard(self)
    local mask=self.frame:CreateMaskTexture()
    mask:SetTexture(media.."CompassGuard.tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    fitRingMask(self,mask)
    return mask
end
local function sameClip(a,b)
    if not a or not b then return a==b end
    if #a.blocks~=#b.blocks then return false end
    for i,box in ipairs(a.blocks) do
        local other=b.blocks[i]
        if box.left~=other.left or box.right~=other.right
            or box.bottom~=other.bottom or box.top~=other.top then return false end
    end
    return true
end
function Surface:bind(host,art,arcs,clip)
    self.visibilityTick=nil
    local localArcs=clip and clip.open or arcs
    if not host or not art or localArcs==0 then self:hide(); return false end
    if not self.frame then self:allocate(host) end
    local f=self.frame
    local atlas=art:GetAtlas()
    local width,height=art:GetSize()
    local reparent=f:GetParent()~=host
    local localClip=self.map and clip and #clip.blocks>0 and clip or nil
    if reparent or self.art~=art or self.atlas~=atlas or self.openArcs~=arcs or self.localArcs~=localArcs
        or self.w~=width or self.h~=height or not sameClip(self.clip,localClip) then
        self:clearBrush()
        self.drawnState=nil
    end
    if reparent then f:Hide(); f:SetParent(host) end
    if self.art~=art then f:ClearAllPoints(); f:SetAllPoints(art); self.art=art end
    if self.atlas~=atlas then self.nativeMask:SetAtlas(atlas,false); self.atlas=atlas end
    if self.map and (width~=self.w or height~=self.h) then
        local radius,cy=A.mapRim(width,height)
        self.ringWidth,self.ringY=radius/.456,cy
        self.ringHeight=self.ringWidth*226/215
        fitRingMask(self,self.cutout)
        if self.guard then fitRingMask(self,self.guard) end
        if self.wideGuard then fitRingMask(self,self.wideGuard) end
    end
    local level=host:GetFrameLevel()+1
    if f:GetFrameLevel()~=level then f:SetFrameLevel(level) end
    local rotating=self.map and art==MinimapCompassTextureUnderlay
    local needsGuard=self.map and (rotating or arcs~=15)
    self.clip=localClip
    -- Only the frame-wide light and patina need to lose a complete sector
    -- around a small button. Located particles use its live rectangle.
    local wide=self.map and arcs~=localArcs
    if needsGuard~=self.guarded or wide~=self.wideMasked then
        if needsGuard and not self.guard then self.guard=newGuard(self) end
        if wide and not self.wideGuard then self.wideGuard=newGuard(self) end
        for _,texture in ipairs(self.textures) do
            local isWide=self.wideTextures[texture]
            local prev=self.guarded and (isWide and self.wideMasked and self.wideGuard or self.guard)
            local nextMask=needsGuard and (isWide and wide and self.wideGuard or self.guard)
            if prev~=nextMask then
                if prev then texture:RemoveMaskTexture(prev) end
                if nextMask then texture:AddMaskTexture(nextMask) end
            end
        end
        self.wideMasked=wide
    end
    self.localArcs=localArcs
    self.rotating,self.guarded,self.openArcs=rotating,needsGuard,arcs
    self.w,self.h=width,height
    self.active=true
    return true
end
function Surface:guardCompass()
    if not self.guarded or not self.active then return true end
    local row=0
    local column=self.localArcs
    if self.rotating then
        local ok,angle=pcall(GetPlayerFacing)
        if ok and A.finite(angle) then
            local folded=math.abs((angle*180/pi+45)%90-45)
            row=1+math.floor(folded/7.5+.5)
        else column=0 end
    end
    local tile=row*16+column
    if tile~=self.guardTile then
        self.guard:SetTexCoord(column/16,(column+1)/16,row/8,(row+1)/8)
        self.guardTile=tile
    end
    if self.wideMasked then
        column=self.rotating and row==0 and 0 or self.openArcs
        tile=row*16+column
        if self.wideTile~=tile then
            self.wideGuard:SetTexCoord(column/16,(column+1)/16,row/8,(row+1)/8)
            self.wideTile=tile
        end
    end
    return true
end
local function sourceVisible(self)
    local art=self.art
    if art.IsForbidden and art:IsForbidden() then return false end
    local host=art:GetParent()
    if host.IsForbidden and host:IsForbidden() then return false end
    if not art:IsVisible() or art:GetAtlas()~=self.atlas or art:GetAlpha()<.001 then return false end
    if self.map then return not (host.StaticOverlayTexture and host.StaticOverlayTexture:IsVisible() and host.StaticOverlayTexture:GetAlpha()>.001) end
    return not ((host.AddAnim and host.AddAnim:IsPlaying()) or
        (host.Shine and host.Shine:IsVisible() and host.Shine:GetAlpha()>.001) or
        (host.Glow and host.Glow:IsVisible() and host.Glow:GetAlpha()>.001))
end
function Surface:sourceVisible()
    if not self.active or not self:guardCompass() then return false end
    local ok,shown=pcall(sourceVisible,self)
    return ok and shown
end

-- Only a single, synchronous driver pass supplies a tick. Events and direct
-- calls reread the native guards, even if the animation clock is paused.
function A.sourceVisibleAt(layer,tick)
    if tick==nil or not layer.active then
        layer.visibilityTick,layer.visibilityBinding=nil,nil
        return layer:sourceVisible()
    end
    local binding=layer.geom or layer.art
    if layer.visibilityTick~=tick or layer.visibilityBinding~=binding then
        layer.visibilityShown=layer:sourceVisible()
        layer.visibilityBinding,layer.visibilityTick=binding,tick
    end
    return layer.visibilityShown
end

-- Cache each location on its texture. A deposited site keeps its seed until
-- its last residue is gone. Opening the tracker never advances this sequence.
local function locate(self,row,seed,i,zone,station,deposit)
    if row.seed==seed and row.zone==zone then return end
    local salt=self.salt+i*91
    local u,v=A.unit(seed,salt),A.unit(seed,salt+1193)
    local lane=deposit and A.depositLane(seed,self.salt,i,A.slots) or station or i
    local track=(lane-1+u)/A.slots
    if self.map then
        local start,span
        if zone=="top" then
            if lane%2==0 then start,span=106,54 else start,span=15,58 end
        elseif lane%4==0 then start,span=282,9
        elseif lane%4==1 then start,span=16,57
        elseif lane%4==2 then start,span=107,53
        else start,span=202,51 end
        row.theta=(start+span*u)*pi/180
        row.sinTheta,row.cosTheta=sin(row.theta),cos(row.theta)
    else
        row.u=.078+.672*track
        row.top=zone=="top" or i%3~=0
    end
    row.seed,row.zone=seed,zone
    row.variant=1+math.floor(v*3)
    row.phase=A.unit(seed,salt+371)
    row.variation=.75+.52*v
    return true
end

local function point(self,r,travel,inset)
    travel=travel or 0
    inset=inset or 0
    if self.map then
        local angle=r.theta+travel
        local radius=self.ringWidth*(.452+inset)
        local c,s=r.cosTheta,r.sinTheta
        if travel~=0 then
            local ct,st=cos(travel),sin(travel)
            c,s=c*ct-s*st,s*ct+c*st
        end
        return radius*c,radius*s+self.ringY,angle+pi*.5
    end
    return self.w*(r.u-.5+travel*.22),self.h*((r.top and .399 or -.39)+inset),0
end

local function condensation(self,s,fx)
    local amount=s.condensation or 0
    local present=amount>.004
    if not present and not self.condensed then return end
    self.condensed=present
    for i,r in ipairs(self.condensate) do
        local mass=present and self.drawBrush and r.localMass or amount
        if mass>.004 then
            -- A thin, uneven film nucleates on the same portions of cool
            -- decoration. The wet beads and runoff parcels have their own mass.
            locate(self,r,s.seed+491,i,"edges")
            local threshold=i==1 and 0 or .60*r.phase
            local cover=A.smooth((mass-threshold)/.32)
            local x,y,angle=point(self,r)
            local width=(20+16*cover)*r.variation*self.profile.scale
            paint(r,condensate[1+r.variant%2],fx*cover*(.22+.73*mass),.91,.97,1,
                x,y,width,angle,not self.map and (7+5*cover)*self.profile.scale or nil)
        else paint(r,nil,0) end
    end
end

local function snowTravel(self,site,reduced)
    if not reduced and site and site.shedRemaining then
        return A.snowSlide(site)/(self.map and self.ringWidth*.452 or self.w*.22)
    end
end
local function deposits(self,s,rows,name,assets,zone,fx,l,reduced)
    for i,site in ipairs(s.sites[name]) do
        local r=rows[i]
        local mass,ice=site.mass,site.ice or 0
        if self.drawBrush and name~="frost" then
            mass=r.localMass
            if name=="wet" then ice=r.localGlaze end
        end
        -- Bonded ice retains its existing footprint when its liquid is swept.
        local m=ice>0 and site.mass+ice or mass
        if m>0 then
            locate(self,r,site.shape,i,site.zone or zone,nil,true)
            local x,y,angle=point(self,r,snowTravel(self,site,reduced))
            local size=self.w*(.024+.166*m^.72)*r.variation*self.depositScale
            local red,green,blue=1,1,1
            local opacity=.93*m^.56
            if name=="frost" then opacity=.78*m^.62; size=size*.76
            elseif name=="wet" then
                local fraction=ice/m
                local removed=ice>0 and (site.mass-mass)/m or 0
                opacity=(.76+.18*l.sun)*m^.52*(self.film or 1)*(1-.68*fraction-removed)
                paint(self.glaze[i],iceAssets[r.variant],fx*.88*m^.52*fraction,.84,.96,1,x,y,size,angle)
            elseif name=="snow" then
                -- A fine bonded layer remains while the outer lip sheds
                -- loose snow. Keep gaps in this narrow band of metal.
                size=size*.84; opacity=.68*m^.70
                green=.88+.12*l.sun; blue=.87+.13*l.moon
            elseif name=="dust" then opacity=.86*m^.64 end
            paint(r,assets[r.variant],fx*opacity,red,green,blue,x,y,size,angle)
        else
            paint(r,nil,0)
            if name=="wet" then paint(self.glaze[i],nil,0) end
        end
    end
end

local function releaseSwat(self,row)
    self.swatRows[row]=false
    self.swatCount=self.swatCount-1
end
local baseParticles={drops=10,flakes=8,grains=6}
local function snowPose(self,r,i,seed,serial,phase,wind,reduced)
    if A.sampleSnowFlight(r,seed,self.salt+211*i+97,serial) then
        if self.map then
            -- Choose either exposed top arc. Its gap around the compass must
            -- never become part of the path between launch and landing.
            local left=r.landing>=.5
            local start,span=left and 106 or 15,left and 54 or 58
            local along=(left and r.landing*2-1 or r.landing*2)*span*pi/180
            r.theta=start*pi/180+along
            r.pathMin,r.pathMax,r.pathScale=-along,span*pi/180-along,.12
        else
            r.u=.078+.672*r.landing
            r.pathMin,r.pathMax,r.pathScale=.078-r.u,.75-r.u,.038
        end
    end
    local offset=reduced and 0 or A.snowFlightOffset(r,phase,self.map and -wind or wind)
    local lift=reduced and 0 or (1-phase)*r.liftScale
    if self.map then
        local angle,radius=r.theta+offset,self.ringWidth*(.452+.003*lift)
        return radius*cos(angle),self.ringY+radius*sin(angle),angle+pi*.5
    end
    return self.w*(r.u-.5+offset),self.h*(.399+.015*lift),0
end

local function moving(self,rows,seed,amount,zone,assets,s,fx,reduced,loop,style,clock)
    local air=s.frozenAir or s
    local base=baseParticles[style]
    local limit=amount>0 and floor(base*self.profile.density+.5) or 0
    if limit>#rows then group(self,limit,1,nil,true,rows[1].artGroup,rows) end
    local visits=max(limit,rows.drawCount or 0)
    rows.drawCount=limit
    for i=1,visits do
        local r=rows[i]
        local station=i<=base and i or 2*(i-base)-1
        local density=i<=limit and A.smooth(amount*(base+1)*1.55-(station-1)*.92) or 0
        local sourceSeed,sourceZone=seed,zone
        if i<=limit and style=="drops" and s.melt*.88>s.rain then
            local water=s.sites.wet[station]
            local liquid=self.drawBrush and self.wet[station].localMass or water.mass
            density=min(1,4*amount*liquid)
            sourceSeed,sourceZone=water.shape,water.zone or "edges"
        end
        if density>0 then
            -- Extra particles borrow a material site but land on a different part of the rail.
            local lane=i<=base and i or (station-1+floor(base*.5))%base+1
            locate(self,r,sourceSeed,i,sourceZone,lane)
            local speed=loop and (1+i%2) or (.7+r.variation*.42)
            local flight=s.flow*speed+r.phase
            local u=reduced and r.phase or flight%1
            local serial=not reduced and floor(flight)
            local swat=self.swats and self.swats[r]
            if self.brushEnabled then r.cycle=serial end
            if r.artGroup then r.artCycle=not loop and serial or 0 end
            if swat then
                if swat.cycle==r.cycle and swat.seed==sourceSeed and clock>=swat.at
                    and (not reduced or clock<swat.at+.65) then
                    density=0
                else releaseSwat(self,r) end
            end
            local opacity=reduced and .7 or envelope(u)
            local span,tint,x,y,angle
            if style=="flakes" then
                local path=reduced and 0 or loop and serial%speed or serial
                x,y,angle=snowPose(self,r,i,sourceSeed,path,u,air.windX,reduced)
                span=.021+.032*r.variation; tint=.91
            else
                local t=u-.5
                local crosswind=air.windX*(self.map and -r.sinTheta or 1)
                local travel
                if style=="drops" then
                    local downhill=self.map and (r.cosTheta>0 and -1 or 1) or 1
                    travel=t*((.10+.15*air.wind)*downhill+.073*crosswind)
                    span=.044+.055*max(air.rain,air.melt*.88); tint=.83
                else
                    travel=t*(.052+.25*crosswind); span=.060+.046*r.variation; tint=.79
                end
                x,y,angle=point(self,r,travel)
            end
            paint(r,assets[r.variant],fx*density*opacity*tint,1,1,1,x,y,self.w*span*self.profile.scale,angle)
        else
            if self.swats and self.swats[r] then releaseSwat(self,r) end
            paint(r,nil,0)
        end
    end
end

-- Each family remembers the inputs that produced its retained texture regions.
-- Zero intensity still gets one pass to hide a previously visible family.
local function changed(cache,key,a,b,c,d,e,f,g)
    local row=cache[key]
    if not cache.reset and row[1]==a and row[2]==b and row[3]==c and row[4]==d
        and row[5]==e and row[6]==f and row[7]==g then return false end
    row[1],row[2],row[3],row[4],row[5],row[6],row[7]=a,b,c,d,e,f,g
    return true
end

-- A deposit can move or change shape even when the average material mass is
-- unchanged. Sample the exact site inputs before reusing its drawn family.
local function sitesChanged(self,s,name,reset)
    local dirty=reset
    local rows,sites=self[name],s.sites[name]
    local checkBrush=self.drawBrush and name~="frost"
    for i=1,#sites do
        local r,site=rows[i],sites[i]
        if checkBrush then
            local mass=A.brushedSite(s,self.key,"inner",name,i)
            local glaze=name=="wet" and A.brushedSite(s,self.key,"inner","glaze",i)
            if r.localMass~=mass or r.localGlaze~=glaze then
                r.localMass,r.localGlaze=mass,glaze
                dirty=true
            end
        end
        if r.lastMass~=site.mass or r.lastIce~=site.ice or r.lastShape~=site.shape
            or r.lastZone~=site.zone or r.lastShed~=site.shedRemaining then
            r.lastMass,r.lastIce,r.lastShape=site.mass,site.ice,site.shape
            r.lastZone,r.lastShed=site.zone,site.shedRemaining
            dirty=true
        end
    end
    return dirty
end

local function reflect(rows,step)
    local shown=false
    for i=1,#rows do
        local r=rows[i]
        if r.shineOffset and r.alpha>0 then
            shown=true
            local alpha=max(.004,A.shineAlpha(r.shineBase,step,r.shineOffset,4096))
            if alpha~=r.alpha then r.texture:SetAlpha(alpha); r.alpha=alpha end
        end
    end
    return shown
end
local function reflectSurface(self)
    local stars=reflect(self.stars,self.shineStep)
    local glints=reflect(self.glints,self.shineStep)
    local hot=self.heatHighlight
    if hot.alpha>0 then
        local alpha=max(.004,A.shineAlpha(hot.shineBase,self.heatStep,hot.shineOffset,4096,true))
        if alpha~=hot.alpha then hot.texture:SetAlpha(alpha); hot.alpha=alpha end
    end
    self.hasReflection=stars or glints
end
function Surface:draw(s,l,options,clock,loop,visibilityChecked,plan)
    if not visibilityChecked and not self:sourceVisible() then self:hide(); return end
    if plan and plan.reflectionsOnly and self.drawTier==options.effekt and self.drawnState==s then
        if plan.shimmer then
            self.shineStep,self.heatStep=plan.shineStep,plan.heatMoving and plan.shineStep or nil
            reflectSurface(self)
        end
        self.drawnClock=clock
        return
    end
    self.brushEnabled,self.paletteSeed=options.wischen,s.seed
    if self.swats and (self.drawnState~=s or not self.brushEnabled or self.drawnClock and clock<self.drawnClock) then
        self:clearBrush()
    end
    local fx=1
    self.profile=A.effectProfiles[options.effekt]
    self.depositScale=1.42*self.profile.scale
    local reduced=options.reduced
    local film=s.film or 1
    self.film=film
    local brushActive=s.brush and A.hasBrushedSites(s,self.key,"inner") or false
    local reset=self.drawnState~=s or self.drawTier~=options.effekt or self.drawReduced~=reduced
        or self.drawLoop~=loop or self.drawBrush~=brushActive or self.drawWiping~=options.wischen
    self.drawTier,self.drawReduced,self.drawLoop,self.drawBrush,self.drawWiping=options.effekt,reduced,loop,brushActive,options.wischen
    local cache=self.familyInputs
    self.resetPose=self.drawnState~=s
    cache.reset=reset
    if reset then plan=nil end
    if not plan or plan.shimmer then
        self.shineStep=not reduced and (plan and plan.shineStep or A.shineStep(clock)) or nil
        self.heatStep=(plan and plan.heatMoving or not plan and s.wet+(s.steam or 0)>.004) and self.shineStep or nil
    end
    local sites=not plan or plan.sites
    local metal=not plan or plan.metal
    local air=not plan or plan.air
    local dustDirty=sites and sitesChanged(self,s,"dust",reset)
    local wetDirty=sites and sitesChanged(self,s,"wet",reset)
    local snowDirty=(sites or plan.snowSlide) and sitesChanged(self,s,"snow",reset)
    local frostDirty=sites and sitesChanged(self,s,"frost",reset)
    local wetStyle=sites and changed(cache,"wet",l.sun,film)
    local snowStyle=sites and changed(cache,"snow",l.sun,l.moon)
    if (not plan or plan.light) and changed(cache,"lighting",l.x,l.y,l.power,l.r,l.g,l.b,s.wet*film) then
        for i,r in ipairs(self.lights) do
            local direction=i<=2 and l.x or l.y
            if i%2==0 then direction=-direction end
            local strength=.11+.60*max(0,direction)
            paint(r,directions[i],min(.91,fx*l.power*strength*(1+.45*s.wet*film)),l.r,l.g,l.b)
        end
    end
    local glow=s.glow or 0
    if metal and changed(cache,"heat",glow) then
        paint(self.heatPatina,"LightSouth",fx*glow*.52,.79+.13*glow,.16+.15*glow,.048+.045*glow)
        paint(self.heatHighlight,"LightNorth",fx*glow*.38,1,.25+.20*glow,.06+.06*glow)
    end
    local filmDirty=metal and changed(cache,"condensation",s.condensation,s.seed)
    if metal and brushActive and (s.condensation or 0)>.004 then
        for i,row in ipairs(self.condensate) do
            local amount=A.brushedSite(s,self.key,"inner","condensation",i)
            if amount~=row.localMass then row.localMass=amount; filmDirty=true end
        end
    end
    if filmDirty then condensation(self,s,fx) end
    if dustDirty then
        deposits(self,s,self.dust,"dust",silt,"edges",fx,l)
    end
    if wetDirty or wetStyle then
        deposits(self,s,self.wet,"wet",beads,"edges",fx,l)
    end
    if snowDirty or snowStyle then
        deposits(self,s,self.snow,"snow",powder,"top",fx,l,reduced)
    end
    if frostDirty then
        deposits(self,s,self.frost,"frost",iceAssets,"edges",fx,l)
    end
    if sites and changed(cache,"crust",s.melt) or snowDirty then
        -- Thin bridges between powder islands disappear first during thaw. Each pair
        -- shares the same position, orientation and design throughout the episode.
        for i,r in ipairs(self.crust) do
            local cap=self.snow[i]
            local mass=brushActive and cap.localMass or s.sites.snow[i].mass
            if mass>0 then
                r.seed=cap.seed
                local x,y,angle=point(self,cap,snowTravel(self,s.sites.snow[i],reduced))
                local size=self.w*(.024+.166*mass^.72)*cap.variation*.84*self.depositScale
                local intact=A.smooth((mass-.16)/.60)*(1-.86*s.melt)
                paint(r,crust[cap.variant],fx*.57*intact,1,.95,.94,x,y,size,angle)
            else paint(r,nil,0) end
        end
    end
    local seed=s.pattern or s.seed
    if (not plan or plan.haze) and changed(cache,"haze",s.mist,s.mist>0 and (s.mistSeed or seed),s.mist>0 and s.blow,s.mist>0 and not reduced and s.flow) then
        for i,r in ipairs(self.haze) do
            locate(self,r,s.mistSeed or seed,i*2,"edges")
            r.artGroup=s.blow>0 and A.weatherPalettes.sandRibbon or nil
            local oscillation=reduced and 0 or sin((loop and 2*pi*s.flow or .31*s.flow)+r.phase*2*pi)
            local x,y,angle=point(self,r,oscillation*.038)
            local sand=s.blow
            paint(r,"Haze",fx*s.mist*(.45+.07*oscillation),.73+.24*sand,.80-.15*sand,.89-.44*sand,x,y,.34*self.w*self.profile.scale,angle)
        end
    end
    local motion=not reduced
    local drops=max(s.rain,s.melt*.88)
    local raining=drops>0
    local dropSeed=s.rainSeed or s.seed
    if air and (changed(cache,"drops",drops,raining and motion and s.flow,raining and dropSeed,
        raining and s.rain,raining and s.wind,raining and s.windX)
        or (s.melt*.88>s.rain and wetDirty) or self.swats) then
        moving(self,self.drops,dropSeed,drops,"edges",trails,s,fx,reduced,loop,"drops",clock)
    end
    local snowing=s.fall>0
    local fallSeed=s.fallSeed or seed
    if air and (changed(cache,"flakes",s.fall,snowing and motion and s.flow,snowing and fallSeed,snowing and s.windX)
        or self.swats) then
        moving(self,self.flakes,fallSeed,s.fall,"top",powder,s,fx,reduced,loop,"flakes",clock)
    end
    local blowing=s.blow>0
    local blowSeed=s.blowSeed or seed
    if air and (changed(cache,"grains",s.blow,blowing and motion and s.flow,blowing and blowSeed,blowing and s.windX)
        or self.swats) then
        moving(self,self.grains,blowSeed,s.blow,"edges",silt,s,fx,reduced,loop,"grains",clock)
    end
    if self.swatCount==0 then self.swats=nil end
    if sites and changed(cache,"glints",l.sun,l.dusk,l.moon,l.x,l.y,film,s.seed) or wetDirty or snowDirty then
        local lightAngle=2*l.x-l.y
        if self.glintAngle~=lightAngle then
            self.glintAngle=lightAngle
            self.glintCos,self.glintSin=cos(lightAngle),sin(lightAngle)
        end
        for i,r in ipairs(self.glints) do
            local index=i*2-1
            local site,cap=s.sites.wet[index],s.sites.snow[index]
            local wet=brushActive and self.wet[index].localMass or site.mass
            local snow=brushActive and self.snow[index].localMass or cap.mass
            local onSnow=snow>wet
            local amount=max(wet,snow)
            local material=onSnow and cap or site
            r.shineOffset=amount>0 and (self.salt+23*i)%128 or nil
            if locate(self,r,material.shape~=0 and material.shape or s.seed,i*2-1,onSnow and "top" or (site.zone or "edges"),nil,true) then
                local phase=r.phase*2*pi
                r.cosPhase,r.sinPhase=cos(phase),sin(phase)
            end
            local x,y,angle=point(self,r,snowTravel(self,material,reduced))
            local sheen=.5+.5*(r.cosPhase*self.glintCos-r.sinPhase*self.glintSin)
            local reflective=amount*(.10+.84*l.sun+.34*l.dusk+.26*l.moon)*film
            if amount==0 and site.mass==0 and cap.mass==0 then
                reflective=i<=2 and .135*l.sun or 0
            end
            paint(r,"Gleam",fx*reflective*(.22+.23*sheen),1,.86+.13*l.moon,.63+.37*l.moon,x,y,self.w*(.039+.022*sheen)*self.profile.scale,angle)
        end
    end
    if (not plan or plan.light) and changed(cache,"stars",l.moon,l.moon>0 and s.seed,l.moon>0 and s.fall,l.moon>0 and s.mist) then
        for i,r in ipairs(self.stars) do
            locate(self,r,s.seed+17,i*2,"top")
            r.shineOffset=(self.salt+41*i)%128
            local x,y=point(self,r)
            paint(r,"Star",fx*l.moon*(.26+.15*r.phase)*(1-.90*s.fall)*(1-.55*s.mist),.74,.84,1,x,y,self.w*(.019+.013*r.variation)*self.profile.scale,0)
        end
    end
    if not plan or plan.shimmer or sites or plan.light then
        reflectSurface(self)
    end
    local flash=0
    if (not plan or plan.flash) and options.blitz and not reduced and s.kind=="storm" then
        local p=(clock+A.unit(s.seed,17)*13)%11.3
        if p<.45 then flash=.47*s.charge*envelope(p/.45) end
    end
    if (not plan or plan.flash) and changed(cache,"flash",flash,flash>0 and seed) then
        locate(self,self.flash,seed,5,"top")
        local x,y,angle=point(self,self.flash)
        paint(self.flash,"Haze",fx*flash,.81,.89,1,x,y,self.w*.32*self.profile.scale,angle)
    end
    if not self.frame:IsShown() then self.frame:Show() end
    self.drawnState,self.drawnClock=s,clock
end

-- Each row is a 32-bit horizontal ink mask from the shipped particle TGA.
-- The first number is its first occupied row in a 32 x 32 grid (top down).
-- Every source texel inside a set cell has alpha >= 32/255. In particular,
-- Beads and Silt retain their transparent gaps at the centre of the sprite.
local inkRows={
    Powder1={13,0x00410000,0x03ff5ff8,0x07fffffc,0x0ffffffe,0x021ffffe},
    Powder2={12,0x00400000,0x01f3f9f0,0x07fbfffc,0x07fffffc,0x0ffffffe,0x00022180},
    Powder3={11,0x00400040,0x01ecccf0,0x03fffff0,0x07fffffc,0x0ffffffc,0x0ffffffc,0x0ffffffc},
    Silt1={13,0x00203000,0x00090040,0x0033e610,0x00113b90,0x0103ffd5,0x0008e480,0x0000e600},
    Silt2={13,0x00040000,0x00019c80,0x004ef980,0x0038ef60,0x0145da10,0x00203e40,0x00042900,0x00010000,0x00000020},
    Silt3={11,0x00004000,0x0001f000,0x00000100,0x00144000,0x20bcd800,0x0025f120,0x0791e900,0x01a70800,0x00000880,0x11061880,0x00010000},
    Beads1={13,0x00200000,0x00700000,0x00780000,0x000180e0,0x00000060},
    Beads2={14,0x00603040,0x00e470e0,0x004e20e0,0x00040040},
    Beads3={13,0x00000080,0x00000180,0x02e00200,0x01e00000,0x00e02600},
    Condensate1={3,0x00001d00,0x0000ffc0,0x0002ffe0,0x007fffe0,0x00fbffe0,0x00f1ffd0,0x06f9ff18,
        0x0ff1ff18,0x1ff1ff18,0x1ff1ff18,0x3ff1ff9c,0x3ff3fffc,0x3ffffffc,0x3ffffffc,0x3fffdffc,
        0x3fff8ffc,0x3fff8ffc,0x3dff8ffc,0x39ff8ffc,0x3dffdffc,0x3dfffffc,0x3ffffffc,0x3ffffffc,
        0x1ffffffc,0x1ffffffc,0x0ffffffc,0x0611e630},
    Condensate2={3,0x00009800,0x0e07fe00,0x3f27ff00,0x3ff7fb80,0x3f7fffc0,0x3fffffe0,0x3ffffff0,
        0x3ffffff8,0x3ffe7ff8,0x3ffe7ffc,0x3f3e7ffc,0x3f3e7ffc,0x3f3ffffc,0x3f3fffec,0x3f3fffec,
        0x3f7ffbcc,0x1ffff3ec,0x1ffff3fc,0x1ffff3fc,0x0ffff3fc,0x0ffff3fc,0x07fff3fc,0x07ffc3bc,
        0x03ffcfdc,0x03ffcffc,0x00ffe7fc,0x00f9c0e0},
    Trail={13,0x07c00000,0x0ffffe00,0x0fffff80,0x0fffff80,0x0ffffe00,0x07800000},
}
local columnBit={}
for i=0,31 do columnBit[i]=2^i end
local function arithmeticBit(bits,mask) return floor(bits/mask)%2 end
local maskedBit=bit and bit.band or bit32 and bit32.band or arithmeticBit
-- Leave the antialiased ends of MapMask and HeaderMask outside the contact
-- area. The rotating mask's selected tile cuts both compass orientations.
local arcs={{12.5,75.5},{105.5,161.5},{201.5,255.5},{281.5,291.5}}
local function nativeNormal(self,x,y)
    if not self.map then
        local u,v=.5+x/self.w,.5-y/self.h
        if u<.07 or u>.76 then return end
        if v>=.045 and v<=.16 then return 0,1 end
        if v>=.837 and v<=.893 then return 0,-1 end
        return
    end
    local dx,dy=x/self.ringWidth,(y-self.ringY)/self.ringWidth
    local radius2=dx*dx+dy*dy
    if radius2<.4548^2 or radius2>.4583^2 then return end
    local quadrant=dx>=0 and (dy>=0 and 0 or 3) or (dy>=0 and 1 or 2)
    if maskedBit(self.localArcs,columnBit[quadrant])==0 then return end
    local degree=math.deg(math.atan2(dy,dx))%360
    local arc=arcs[quadrant+1]
    if degree<arc[1] or degree>arc[2] then return end
    if self.rotating then
        if self.guardTile==0 then return end
        local bearing=(floor(self.guardTile/16)-1)*7.5
        local clearance=min(abs((degree-bearing+45)%90-45),abs((degree+bearing+45)%90-45))
        if clearance<16 then return end
    end
    dy=y-self.ringY
    local radius=math.sqrt(x*x+dy*dy)
    return x/radius,dy/radius
end

local function surfaceContact(self,edge,r,x0,y0,x1,y1,dx,dy,length,cx,cy,w,h,halfW,halfH)
    local rows=inkRows[r.asset]
    if not rows then return end
    rows=r.paletteMask or rows
    local first,count=rows[1],#rows-1
    -- SetRotation rotates the ink inside the fixed texture quad. First clip
    -- the stroke to its occupied rows in the texture's oriented coordinates.
    if r.inkAngle~=r.angle then r.tx,r.ty=cos(r.angle),sin(r.angle); r.inkAngle=r.angle end
    local tx,ty=r.tx,r.ty
    local offset=(.5-(first+count*.5)/32)*h
    local enter,leave=A.brushHit(x0,y0,x1,y1,cx-ty*offset,cy+tx*offset,-ty,tx,w,h*count/32)
    if not enter then return end
    local steps=max(1,math.ceil(length*(leave-enter)/min(.36,w/48,h/48)))
    for i=0,steps do
        local t=enter+(leave-enter)*i/steps
        local x,y=x0+dx*t,y0+dy*t
        local sx,sy=x-cx,y-cy
        if abs(sx)<=halfW and abs(sy)<=halfH then
            local col=floor(32*(.5+(sx*tx+sy*ty)/w))
            local row=floor(32*(.5+(sx*ty-sy*tx)/h))
            local bits=row>=first and rows[row-first+2]
            local mask=columnBit[col]
            if bits and mask and maskedBit(bits,mask)~=0 then
                local nx,ny=nativeNormal(self,x,y)
                if nx and A.edgeClear(edge.geom,x,y,nx,ny,.06,.06) then return x,y,nx,ny end
            end
        end
    end
end

local brushGroups={
    {rows="snow",site="snow"},{rows="wet",site="wet"},{rows="dust",site="dust"},{rows="condensate",site="condensation"},
    {rows="drops",particle="water"},{rows="flakes",particle="snow"},{rows="grains",particle="sand"},
}
local function canMove(self,s,group,r,i)
    if group.particle then return true end
    if group.site=="condensation" then
        if r.seed~=s.seed+491 then return false end
    else
        local site=s.sites[group.site][i]
        if r.seed~=site.shape or (site.zone and r.zone~=site.zone) then return false end
    end
    return A.brushedSite(s,self.key,"inner",group.site,i)>0
end
function Surface:brush(s,edge,x0,y0,x1,y1,force,reduced,clock,tick,ui)
    if not self.brushEnabled or self.drawnState~=s or not edge.active or edge.geom.anchor~=self.art
        or not A.sourceVisibleAt(self,tick) or not self.frame:IsVisible() or not A.sourceVisibleAt(edge,tick) then return false end
    local dx,dy=x1-x0,y1-y0
    local length=math.sqrt(dx*dx+dy*dy)
    if length==0 or not A.finite(force) or force<=0 or force>1 then return false end
    -- The stroke is already in anchor units. A child frame draws textures
    -- in its inherited units even when the decorative anchor is scaled.
    local frameScale,anchorScale=self.frame:GetEffectiveScale(),self.art:GetEffectiveScale()
    if not A.finite(frameScale) or not A.finite(anchorScale) or frameScale<=0 or anchorScale<=0 then return false end
    local scale=frameScale/anchorScale
    local minX,maxX,minY,maxY=min(x0,x1),max(x0,x1),min(y0,y1),max(y0,y1)
    local changed,checked=false,false
    for _,group in ipairs(brushGroups) do
        for i,r in ipairs(self[group.rows]) do
            if r.alpha>0 then
                local cx,cy=r.x*scale,r.y*scale
                local w,h=r.size*scale,(r.height or r.size)*scale
                local halfW,halfH=w*.5,h*.5
                local x,y,nx,ny
                -- The rotating ink is also clipped to this fixed screen-aligned widget
                -- rectangle by surfaceContact. Every possible painted hit lies inside it.
                if cx+halfW>=minX and cx-halfW<=maxX and cy+halfH>=minY and cy-halfH<=maxY
                    and canMove(self,s,group,r,i) then
                    x,y,nx,ny=surfaceContact(self,edge,r,x0,y0,x1,y1,dx,dy,length,cx,cy,w,h,halfW,halfH)
                end
                if x then
                    if not checked then
                        -- A pin, tracker label or native warning can move between
                        -- layout refreshes. Recheck only after finding actual ink.
                        local host,art,open=A.findSurface(self.key,ui,true)
                        if host~=edge.geom.owner or art~=self.art or open~=self.openArcs then return false end
                        checked=true
                    end
                    local kind,mass
                    if group.site then
                        kind,mass=A.displace(s,self.key,"inner",group.site,i,force)
                    else
                        kind,mass=group.particle,force*r.alpha*.12
                        local swat=r.swatRecord
                        swat.seed,swat.cycle,swat.at=r.seed,r.cycle,clock
                        if not self.swatRows[r] then self.swatCount=self.swatCount+1 end
                        self.swats=self.swatRows
                        self.swats[r]=swat
                        edge:brushWake(clock+.65)
                        paint(r,nil,0)
                    end
                    if kind then
                        edge:brushBurst(kind,x,y,nx,ny,dx,dy,mass,reduced,clock)
                        changed=true
                    end
                end
            end
        end
    end
    return changed
end
