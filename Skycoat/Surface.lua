local addonName, A = ...
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local sin,cos,pi=math.sin,math.cos,math.pi
local max,min,abs,floor=math.max,math.min,math.abs,math.floor
local Surface={}
Surface.__index=Surface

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

local function paint(r,asset,alpha,red,green,blue,x,y,size,angle,height)
    local self=r.surface
    local clip=self.map and not r.wide and self.clip
    if clip and alpha>=.004 and x and not A.edgeClear(clip,x,y,-sin(angle),cos(angle),size*.5,(height or size)*.5) then
        alpha=0
    end
    alpha=math.floor(min(1,max(0,alpha))*4096+.5)/4096
    if alpha<.004 then
        if r.alpha>0 then r.texture:Hide(); r.alpha=0 end
        return
    end
    local t=r.texture or acquire(r)
    if r.asset~=asset then t:SetTexture(media..asset..".tga"); r.asset=asset end
    if x then
        if x~=r.x or y~=r.y then
            t:SetPoint("CENTER",self.frame,"CENTER",x,y); r.x,r.y=x,y
            if A.countBenchmark then A.countBenchmark("SetPoint") end
        end
        if size~=r.size or height~=r.height then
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
    self.swats=nil
end
function Surface:hide()
    if self.frame and self.frame:IsShown() then self.frame:Hide() end
    self.drawnState,self.swats=nil,nil
    self.active=false
end
function Surface:allocate(host)
    local f=CreateFrame("Frame",nil,host)
    f:Hide(); f:EnableMouse(false); f:EnableMouseWheel(false)
    self.frame=f
    A.ownedFrames[f]=true
    self.textures={}
    self.wideTextures={}
    self.layers={}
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
    local function group(n,sub,blend)
        local rows={}
        for i=1,n do
            rows[i]=region(self,sub,false,blend)
        end
        return rows
    end
    self.dust=group(A.slots,-4)
    self.condensate=group(A.slots,-3)
    self.wet=group(A.slots,-3)
    self.glaze=group(A.slots,-2)
    self.snow=group(A.slots,-2)
    self.crust=group(A.slots,-2)
    self.frost=group(A.slots,-1)
    self.haze=group(3,0)
    self.drops=group(10,1)
    self.flakes=group(8,1)
    self.grains=group(6,1)
    self.glints=group(5,2)
    self.stars=group(5,2)
    self.flash=group(1,3,"ADD")[1]
end
-- The cutout and compass guard share one normalized drawing. Fit both to
-- the painted rim, while the Blizzard alpha mask stays on the full atlas.
local function fitRingMask(self,mask)
    mask:ClearAllPoints()
    mask:SetSize(self.ringWidth,self.ringHeight)
    mask:SetPoint("CENTER",self.frame,"CENTER",0,self.ringY+.012*self.ringHeight)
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
        self.drawnState,self.swats=nil,nil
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
        local function guard()
            local mask=f:CreateMaskTexture()
            mask:SetTexture(media.."CompassGuard.tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            fitRingMask(self,mask)
            return mask
        end
        if needsGuard and not self.guard then self.guard=guard() end
        if wide and not self.wideGuard then self.wideGuard=guard() end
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
    if self.rotating then
        local ok,angle=pcall(GetPlayerFacing)
        if not ok or not A.finite(angle) then self:hide(); return false end
        local folded=math.abs((angle*180/pi+45)%90-45)
        row=1+math.floor(folded/7.5+.5)
    end
    local column=self.localArcs
    local tile=row*16+column
    if tile~=self.guardTile then
        self.guard:SetTexCoord(column/16,(column+1)/16,row/8,(row+1)/8)
        self.guardTile=tile
    end
    if self.wideMasked then
        column=self.openArcs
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
    if (art.IsForbidden and art:IsForbidden()) or (art:GetParent().IsForbidden and art:GetParent():IsForbidden()) then return false end
    if not art:IsVisible() or art:GetAtlas()~=self.atlas or art:GetAlpha()<.001 then return false end
    local host=art:GetParent()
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

-- Cache each location on its texture. A deposited site keeps its seed until
-- its last residue is gone. Opening the tracker never advances this sequence.
local function locate(self,row,seed,i,zone)
    if row.seed==seed and row.zone==zone then return end
    local salt=self.salt+i*91
    local u,v=A.unit(seed,salt),A.unit(seed,salt+1193)
    local track=(i-1+u)/A.slots
    if self.map then
        local start,span
        if zone=="top" then
            if i%2==0 then start,span=106,54 else start,span=15,58 end
        elseif i%4==0 then start,span=282,9
        elseif i%4==1 then start,span=16,57
        elseif i%4==2 then start,span=107,53
        else start,span=202,51 end
        row.theta=(start+span*u)*pi/180
    else
        row.u=.078+.672*track
        row.top=zone=="top" or i%3~=0
    end
    row.seed,row.zone=seed,zone
    row.variant=1+math.floor(v*3)
    row.phase=A.unit(seed,salt+371)
    row.variation=.75+.52*v
end

local function point(self,r,travel,inset)
    travel=travel or 0
    inset=inset or 0
    if self.map then
        local angle=r.theta+travel
        local radius=self.ringWidth*(.452+inset)
        return radius*cos(angle),radius*sin(angle)+self.ringY,angle+pi*.5
    end
    return self.w*(r.u-.5+travel*.22),self.h*((r.top and .399 or -.39)+inset),0
end

local function condensation(self,s,fx)
    local amount=s.condensation or 0
    local present=amount>.004
    if not present and not self.condensed then return end
    self.condensed=present
    for i,r in ipairs(self.condensate) do
        local mass=s.brush and A.brushedSite(s,self.key,"inner","condensation",i) or amount
        if mass>.004 then
            -- A thin, uneven film nucleates on the same portions of cool
            -- decoration. The wet beads and runoff parcels have their own mass.
            locate(self,r,s.seed+491,i,"edges")
            local threshold=i==1 and 0 or .60*r.phase
            local cover=A.smooth((mass-threshold)/.32)
            local x,y,angle=point(self,r)
            local width=(20+16*cover)*r.variation
            paint(r,"Condensate"..(1+r.variant%2),fx*cover*(.22+.73*mass),.91,.97,1,
                x,y,width,angle,not self.map and (7+5*cover) or nil)
        else paint(r,nil,0) end
    end
end

local function snowTravel(self,site,reduced)
    if not reduced and site and site.shedRemaining then
        return A.snowSlide(site)/(self.map and self.ringWidth*.452 or self.w*.22)
    end
end
local function deposits(self,s,rows,name,prefix,zone,fx,l,reduced)
    for i,site in ipairs(s.sites[name]) do
        local r=rows[i]
        local mass,ice=site.mass,site.ice or 0
        if s.brush and name~="frost" then
            mass=A.brushedSite(s,self.key,"inner",name,i)
            if name=="wet" then ice=A.brushedSite(s,self.key,"inner","glaze",i) end
        end
        -- Bonded ice retains its existing footprint when its liquid is swept.
        local m=ice>0 and site.mass+ice or mass
        if m>0 then
            locate(self,r,site.shape,i,site.zone or zone)
            local x,y,angle=point(self,r,snowTravel(self,site,reduced))
            local size=self.w*(.024+.166*m^.72)*r.variation*self.depositScale
            local red,green,blue=1,1,1
            local opacity=.93*m^.56
            if name=="frost" then opacity=.78*m^.62; size=size*.76
            elseif name=="wet" then
                local fraction=ice/m
                local removed=ice>0 and (site.mass-mass)/m or 0
                opacity=(.76+.18*l.sun)*m^.52*(self.film or 1)*(1-.68*fraction-removed)
                paint(self.glaze[i],"Ice"..r.variant,fx*.88*m^.52*fraction,.84,.96,1,x,y,size,angle)
            elseif name=="snow" then
                -- A fine bonded layer remains while the outer lip sheds
                -- loose snow. Keep gaps in this narrow band of metal.
                size=size*.84; opacity=.68*m^.70
                green=.88+.12*l.sun; blue=.87+.13*l.moon
            elseif name=="dust" then opacity=.86*m^.64 end
            paint(r,prefix..r.variant,fx*opacity,red,green,blue,x,y,size,angle)
        else
            paint(r,nil,0)
            if name=="wet" then paint(self.glaze[i],nil,0) end
        end
    end
end

local function moving(self,rows,seed,amount,zone,asset,s,fx,reduced,loop,style,clock)
    for i,r in ipairs(rows) do
        local density=A.smooth(amount*(#rows+1)*self.motionDensity-(i-1)*.92)
        local sourceSeed,sourceZone=seed,zone
        if style=="drops" and s.melt*.88>s.rain then
            local water=s.sites.wet[i]
            local liquid=s.brush and A.brushedSite(s,self.key,"inner","wet",i) or water.mass
            density=min(1,4*amount*liquid)*A.smooth(#rows*self.motionDensity-i+1)
            sourceSeed,sourceZone=water.shape,water.zone or "edges"
        end
        if density>0 then
            locate(self,r,sourceSeed,i,sourceZone)
            local speed=loop and (1+i%2) or (.7+r.variation*.42)
            local u=reduced and r.phase or (s.flow*speed+r.phase)%1
            local swat=self.swats and self.swats[r]
            if self.brushEnabled then r.cycle=floor(s.flow*speed+r.phase) end
            if swat then
                if swat.cycle==r.cycle and swat.seed==sourceSeed and clock>=swat.at and clock<swat.expires then
                    density=0
                else self.swats[r]=nil end
            end
            local envelope=reduced and .7 or sin(pi*u)^2
            local t=u-.5
            local crosswind=s.windX*(self.map and -sin(r.theta) or 1)
            local travel,span,tint
            if style=="drops" then
                local downhill=self.map and (cos(r.theta)>0 and -1 or 1) or 1
                travel=t*((.10+.15*s.wind)*downhill+.073*crosswind)
                span=.044+.055*amount; tint=.83
            elseif style=="flakes" then
                travel=t*(.046+.12*crosswind); span=.021+.032*r.variation; tint=.91
            else
                travel=t*(.052+.25*crosswind); span=.060+.046*r.variation; tint=.79
            end
            local x,y,angle=point(self,r,travel)
            local texture=asset..(style=="drops" and "" or r.variant)
            paint(r,texture,fx*density*envelope*tint,1,1,1,x,y,self.w*span,angle)
        else paint(r,nil,0) end
    end
end

local directions={"LightEast","LightWest","LightNorth","LightSouth"}
local depositScale={.73,1,1.42}
local motionDensity={.54,1,1.55}
function Surface:draw(s,l,options,clock,loop,visibilityChecked)
    if not visibilityChecked and not self:sourceVisible() then self:hide(); return end
    self.brushEnabled=options.wischen
    if self.drawnState~=s or not self.brushEnabled or (self.drawnClock and clock<self.drawnClock) then self.swats=nil end
    local fx=A.effectGain[options.effekt]
    self.depositScale=depositScale[options.effekt]
    self.motionDensity=motionDensity[options.effekt]
    local reduced=options.reduced
    local film=s.film or 1
    self.film=film
    local direction={l.x,-l.x,l.y,-l.y}
    for i,r in ipairs(self.lights) do
        local strength=.11+.60*max(0,direction[i])
        paint(r,directions[i],min(.91,fx*l.power*strength*(1+.45*s.wet*film)),l.r,l.g,l.b)
    end
    local glow=s.glow or 0
    paint(self.heatPatina,"LightSouth",fx*glow*.52,.79+.13*glow,.16+.15*glow,.048+.045*glow)
    paint(self.heatHighlight,"LightNorth",fx*glow*.38,1,.25+.20*glow,.06+.06*glow)
    condensation(self,s,fx)
    deposits(self,s,self.dust,"dust","Silt","edges",fx,l)
    deposits(self,s,self.wet,"wet","Beads","edges",fx,l)
    deposits(self,s,self.snow,"snow","Powder","top",fx,l,reduced)
    deposits(self,s,self.frost,"frost","Ice","edges",fx,l)
    -- Thin bridges between powder islands disappear first during thaw. Each pair
    -- shares the same position, orientation and design throughout the episode.
    for i,r in ipairs(self.crust) do
        local cap=self.snow[i]
        local mass=s.brush and A.brushedSite(s,self.key,"inner","snow",i) or s.sites.snow[i].mass
        if mass>0 then
            local x,y,angle=point(self,cap,snowTravel(self,s.sites.snow[i],reduced))
            local size=self.w*(.024+.166*mass^.72)*cap.variation*.84*self.depositScale
            local intact=A.smooth((mass-.16)/.60)*(1-.86*s.melt)
            paint(r,"Crust"..cap.variant,fx*.57*intact,1,.95,.94,x,y,size,angle)
        else paint(r,nil,0) end
    end
    local seed=s.pattern or s.seed
    for i,r in ipairs(self.haze) do
        locate(self,r,s.mistSeed or seed,i*2,"edges")
        local oscillation=reduced and 0 or sin((loop and 2*pi*s.flow or .31*s.flow)+r.phase*2*pi)
        local x,y,angle=point(self,r,oscillation*.038)
        local sand=s.blow
        paint(r,"Haze",fx*s.mist*(.45+.07*oscillation),.73+.24*sand,.80-.15*sand,.89-.44*sand,x,y,.34*self.w,angle)
    end
    moving(self,self.drops,s.rainSeed or s.seed,max(s.rain,s.melt*.88),"edges","Trail",s,fx,reduced,loop,"drops",clock)
    moving(self,self.flakes,s.fallSeed or seed,s.fall,"top","Powder",s,fx,reduced,loop,"flakes",clock)
    moving(self,self.grains,s.blowSeed or seed,s.blow,"edges","Silt",s,fx,reduced,loop,"grains",clock)
    for i,r in ipairs(self.glints) do
        local index=i*2-1
        local site,cap=s.sites.wet[index],s.sites.snow[index]
        local wet=s.brush and A.brushedSite(s,self.key,"inner","wet",index) or site.mass
        local snow=s.brush and A.brushedSite(s,self.key,"inner","snow",index) or cap.mass
        local onSnow=snow>wet
        local amount=max(wet,snow)
        local material=onSnow and cap or site
        locate(self,r,material.shape~=0 and material.shape or s.seed,i*2-1,onSnow and "top" or (site.zone or "edges"))
        local x,y,angle=point(self,r,snowTravel(self,material,reduced))
        local sheen=.5+.5*cos(r.phase*2*pi+2*l.x-l.y)
        local reflective=amount*(.10+.84*l.sun+.34*l.dusk+.26*l.moon)*film
        if amount==0 and site.mass==0 and cap.mass==0 then
            reflective=i<=2 and .135*l.sun or 0
        end
        paint(r,"Gleam",fx*reflective*(.22+.23*sheen),1,.86+.13*l.moon,.63+.37*l.moon,x,y,self.w*(.039+.022*sheen),angle)
    end
    for i,r in ipairs(self.stars) do
        locate(self,r,s.seed+17,i*2,"top")
        local x,y=point(self,r)
        paint(r,"Star",fx*l.moon*(.26+.15*r.phase)*(1-.90*s.fall)*(1-.55*s.mist),.74,.84,1,x,y,self.w*(.019+.013*r.variation),0)
    end
    local flash=0
    if options.blitz and not reduced and s.kind=="storm" then
        local p=(clock+A.unit(s.seed,17)*13)%11.3
        if p<.45 then flash=.47*s.charge*sin(pi*p/.45)^2 end
    end
    locate(self,self.flash,seed,5,"top")
    local x,y,angle=point(self,self.flash)
    paint(self.flash,"Haze",fx*flash,.81,.89,1,x,y,self.w*.32,angle)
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
    local degree=math.deg(math.atan2(dy,dx))%360
    local quadrant=floor(degree/90)
    local arc=arcs[quadrant+1]
    if degree<arc[1] or degree>arc[2] or floor(self.localArcs/2^quadrant)%2==0 then return end
    if self.rotating then
        local bearing=(floor(self.guardTile/16)-1)*7.5
        local clearance=min(abs((degree-bearing+45)%90-45),abs((degree+bearing+45)%90-45))
        if clearance<16 then return end
    end
    dy=y-self.ringY
    local radius=math.sqrt(x*x+dy*dy)
    return x/radius,dy/radius
end

local function surfaceContact(self,edge,r,x0,y0,x1,y1,dx,dy,length,scale)
    local rows=inkRows[r.asset]
    local first,count=rows[1],#rows-1
    local cx,cy=r.x*scale,r.y*scale
    local w,h=r.size*scale,(r.height or r.size)*scale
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
        if abs(sx)<=w*.5 and abs(sy)<=h*.5 then
            local col=floor(32*(.5+(sx*tx+sy*ty)/w))
            local row=floor(32*(.5+(sx*ty-sy*tx)/h))
            local bits=row>=first and rows[row-first+2]
            if bits and columnBit[col] and floor(bits/columnBit[col])%2==1 then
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
    if r.alpha==0 then return false end
    if group.particle then return true end
    if group.site=="condensation" then
        if r.seed~=s.seed+491 then return false end
    else
        local site=s.sites[group.site][i]
        if r.seed~=site.shape or (site.zone and r.zone~=site.zone) then return false end
    end
    return A.brushedSite(s,self.key,"inner",group.site,i)>0
end
function Surface:brush(s,edge,x0,y0,x1,y1,force,reduced,clock)
    if not self.brushEnabled or self.drawnState~=s or not edge.active or edge.geom.anchor~=self.art
        or not self:sourceVisible() or not self.frame:IsVisible() or not edge:sourceVisible() then return false end
    local dx,dy=x1-x0,y1-y0
    local length=math.sqrt(dx*dx+dy*dy)
    if length==0 or not A.finite(force) or force<=0 or force>1 then return false end
    -- The stroke is already in anchor units. A child frame draws textures
    -- in its inherited units even when the decorative anchor is scaled.
    local frameScale,anchorScale=self.frame:GetEffectiveScale(),self.art:GetEffectiveScale()
    if not A.finite(frameScale) or not A.finite(anchorScale) or frameScale<=0 or anchorScale<=0 then return false end
    local scale=frameScale/anchorScale
    local changed,checked=false,false
    for _,group in ipairs(brushGroups) do
        for i,r in ipairs(self[group.rows]) do
            if canMove(self,s,group,r,i) then
                local x,y,nx,ny=surfaceContact(self,edge,r,x0,y0,x1,y1,dx,dy,length,scale)
                if x then
                    if not checked then
                        -- A pin, tracker label or native warning can move between
                        -- layout refreshes. Recheck only after finding actual ink.
                        local host,art,open=A.findSurface(self.key)
                        if host~=edge.geom.owner or art~=self.art or open~=self.openArcs then return false end
                        checked=true
                    end
                    local kind,mass
                    if group.site then
                        kind,mass=A.displace(s,self.key,"inner",group.site,i,force)
                    else
                        kind,mass=group.particle,force*r.alpha*.12
                        self.swats=self.swats or {}
                        self.swats[r]={seed=r.seed,cycle=r.cycle,at=clock,expires=clock+.65}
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
