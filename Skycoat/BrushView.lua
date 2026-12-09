local _, A = ...
local abs,min,max,sqrt=math.abs,math.min,math.max,math.sqrt
local Overhang=A.Overhang

local function slab(enter,leave,start,delta,low,high)
    if abs(delta)<.0000001 then
        if start>=low and start<=high then return enter,leave end
        return
    end
    local a,b=(low-start)/delta,(high-start)/delta
    enter,leave=max(enter,min(a,b)),min(leave,max(a,b))
    if enter<=leave then return enter,leave end
end

-- Return entry and exit on the swept segment. The tangent and outward
-- normal are the same basis as the four visible texture vertices.
function A.brushHit(x0,y0,x1,y1,cx,cy,nx,ny,w,h)
    local x,y=x0-cx,y0-cy
    local dx,dy=x1-x0,y1-y0
    local enter,leave=slab(0,1,x*ny-y*nx,dx*ny-dy*nx,-w*.5,w*.5)
    if enter then return slab(enter,leave,x*nx+y*ny,dx*nx+dy*ny,-h*.5,h*.5) end
end

-- WoW textures have no alpha readback. Eight rows of painted cells, sampled
-- from the shipped TGA alpha, retain the gaps above dunes, below hanging
-- pieces and between grains. The top row starts at the outward vertex.
local coverage={
    SnowLip1="ffffff7f7f7f4e02", SnowLip2="fffffffffe5e0e0c", SnowLip3="ffffffff7e0e0404",
    OverBank1="000012367fffffff", OverBank2="0000043e7effffff", OverBank3="0000007c7effffff",
    OverBead="00187effffff7e3c", OverDrop="3c7cfefe7c383818", OverGrain="000000887bffffff",
    OverFlake1="003c7e7e7e7e3c00", OverFlake2="083c7e3e7c7e3e10", OverFlake3="181a7e7e7e7e5818",
    FlowDrift1="40f0f0f0787c7eff", FlowDrift2="000070f0fe7e7fff", FlowDrift3="00383878fcfeffff",
    FlowSlip1="00607078fcfeff7f", FlowSlip2="002070f0f4feff7f", FlowRill="000000787cfeff43",
    FlowPuddle1="006060f2f6ff7f1f", FlowPuddle2="00068fcf7f7f3f1c",
    SandDrift1="00607070787cfeff", SandDrift2="002030387c7effff",
    SandCrest1="00207078787cfeff", SandCrest2="001038787c7efeff",
    SandCrestCut1="00001038787cfeff", SandCrestCut2="000008185c7efeff",
    SandWet11="0000000000181c1c", SandWet12="0000006070707060",
    SandWet21="00000000000c0e0e", SandWet22="0000003070707070",
    SandDryRim11="000000000018141c", SandDryRim12="0000002040507070",
    SandDryRim21="00000000000c0a0e", SandDryRim22="0000002070507070",
    SandWash="000060f8fcffe000", SandWashPool1="000000e0f0703818",
    SandWashPool2="000000060f0f1e08",
    SandRibbon1="2070f8fefeff1f04", SandRibbon2="7072fffffefe3e00",
    SandCurl1="0060f0e0707e1e00", SandCurl2="003e7ef0f0f06000",
    SandGrains1="000c0cdefe612000", SandGrains2="0030332d0ecec000",
    SandStrike1="00c0f0f8fcfe1800", SandStrike2="0040fefcf8f0c000",
    Condensate1="0c3effffffffff7f", Condensate2="08feffffffff7f7f",
}
local empty={}
local masks={}
local function paintedRuns(asset)
    if masks[asset] then return masks[asset] end
    local variant,stage=asset:match("^FlowFreeze(%d)(%d)$")
    local rows=coverage[asset] or variant and coverage["FlowPuddle"..variant]
    if not rows then return end
    local runs={}
    -- The crystal front advances from atlas-left. Preserve its bonded end.
    local first=stage and 2*tonumber(stage) or 0
    for row=0,7 do
        local bits=tonumber(rows:sub(row*2+1,row*2+2),16)
        local left
        for col=0,8 do
            if col<8 and col>=first and math.floor(bits/2^col)%2==1 then
                left=left or col
            elseif left then
                runs[#runs+1]={left/8,col/8,row/8,(row+1)/8}
                left=nil
            end
        end
    end
    masks[asset]=runs
    return runs
end
-- These packed alpha masks are immutable for the lifetime of the addon.
for asset in pairs(coverage) do paintedRuns(asset) end
for variant=1,2 do
    for stage=1,3 do paintedRuns("FlowFreeze"..variant..stage) end
end

local bits={}
for i=0,31 do bits[i]=2^i end
-- Walk exactly the mask cells the stroke crosses in artwork space. A mirror
-- or horizontal crop is already included in u and du. No per-stroke arrays.
local function hitVariant(rows,r,enter,leave,u,v,du,dv,stroke)
    local x,y=max(0,min(31,math.floor((u+enter*du)*32))),max(0,min(31,math.floor((v+enter*dv)*32)))
    local stepX,stepY=du>0 and 1 or -1,dv>0 and 1 or -1
    local deltaX,deltaY=du~=0 and 1/(32*abs(du)) or math.huge,dv~=0 and 1/(32*abs(dv)) or math.huge
    local nextX=du~=0 and (((du>0 and x+1 or x)/32-u)/du) or math.huge
    local nextY=dv~=0 and (((dv>0 and y+1 or y)/32-v)/dv) or math.huge
    local first
    while x>=0 and x<=31 and y>=0 and y<=31 do
        local last=min(leave,nextX,nextY)
        local mask=y>=rows[1] and rows[y-rows[1]+2]
        if last>enter and mask and math.floor(mask/bits[x])%2~=0 then
            -- Step just inside the first painted texel at an entering boundary.
            local a=enter+min((last-enter)*.5,.000001)
            if not stroke then return a end
            first=first or a
            A.sandContact(stroke,r,a,last)
        end
        if last>=leave then break end
        if nextX<=last then x,nextX=x+stepX,nextX+deltaX end
        if nextY<=last then y,nextY=y+stepY,nextY+deltaY end
        enter=last
    end
    return first
end

local function hitPaint(r,x0,y0,x1,y1,stroke)
    local enter,leave=A.brushHit(x0,y0,x1,y1,r.x,r.y,r.nx,r.ny,r.w,r.h)
    if not enter then return end
    local runs=masks[r.asset]
    if not runs and not r.paletteMask then return end
    local x,y=x0-r.x,y0-r.y
    local dx,dy=x1-x0,y1-y0
    local u=.5+(x*r.ny-y*r.nx)/r.w
    local v=.5-(x*r.nx+y*r.ny)/r.h
    local du,dv=(dx*r.ny-dy*r.nx)/r.w,-(dx*r.nx+dy*r.ny)/r.h
    local left,right=r.uvLeft or 0,r.uvRight or 1
    u,du=left+(right-left)*u,(right-left)*du
    if r.paletteMask then return hitVariant(r.paletteMask,r,enter,leave,u,v,du,dv,stroke) end
    local first
    for _,cell in ipairs(runs) do
        local a,b=slab(enter,leave,u,du,cell[1],cell[2])
        if a then
            a,b=slab(a,b,v,dv,cell[3],cell[4])
            if a then
                if not first or a<first then first=a end
                if stroke then A.sandContact(stroke,r,a,b) end
            end
        end
    end
    return first
end

-- Project to an existing exposed line or circular arc. For particles the
-- half-diagonal must fit wholly outside the HUD and inside its weather band.
-- Runoff routes include the short turns missing from the straight metal rails.
local function projection(part,route,x,y,hintX,hintY,half,reach)
    local length=part.len or part.length
    if not length then return end
    local radius=part.r or part.radius
    local ox,oy,at,d,nx,ny
    if radius then
        ox,oy=x-part.cx,y-part.cy
        -- Both inward and outward turns are confined to the same weather band.
        local far=radius+reach+2.000001
        if abs(ox)>far or abs(oy)>far then return end
        local radial=sqrt(ox*ox+oy*oy)
        if radial<.001 then return end
        local normal=part.normal or 1
        nx,ny=normal*ox/radial,normal*oy/radial
        d=normal*(radial-radius)
    else
        ox,oy=x-part.x1,y-part.y1
        nx,ny=part.nx,part.ny
        d=ox*nx+oy*ny
    end
    if nx*hintX+ny*hintY<.45 then return end
    if half then
        if d<half or d>reach-half then return end
    elseif d< -8 or d>reach+2 then return end
    if radius then
        at=((math.atan2(oy,ox)-(part.a or part.angle))*(part.turn or 1)%(2*math.pi))*radius
    else
        at=(ox*(part.dx or part.x2-part.x1)+oy*(part.dy or part.y2-part.y1))/length
    end
    if at<-.00001 or at>length+.00001 then return end
    if route then
        local _,_,_,_,open,room=A.runoffPoint(route,(part.from+at)/route.length)
        if not open or half and room<half then return end
    elseif half and (at<half or at>length-half) then return end
    return d,nx,ny
end
local function lip(self,x,y,nx,ny,half)
    local best,bx,by
    for _,seg in ipairs(self.geom.segments) do
        local d,xx,yy=projection(seg,nil,x,y,nx,ny,half,self.profile.reach)
        if d and (not best or abs(d)<abs(best)) then
            if half then return d end
            best,bx,by=d,xx,yy
        end
    end
    for _,route in ipairs(self.routes) do
        for _,seg in ipairs(route.parts) do
            local d,xx,yy=projection(seg,route,x,y,nx,ny,half,self.profile.reach)
            if d and (not best or abs(d)<abs(best)) then
                if half then return d end
                best,bx,by=d,xx,yy
            end
        end
    end
    return best,bx,by
end

local maxParticles=30
local snowSpray={"OverFlake1","OverFlake2","OverFlake3"}
local sandSpray={"SandStrike1","SandStrike2"}
function Overhang:prepareBrush(spray)
    if not self.savedSwats then self.savedSwats={} end
    if not spray or self.particles then return end
    local rows={}
    for i=1,maxParticles do
        rows[i]={kind=false,born=false,nx=0,ny=0,life=0,reach=0,lift=0,w=0,h=0,
            asset=false,seed=0,x=0,y=0,q=0,alpha=0}
    end
    self.particles,self.particleCount=rows,0
end
function Overhang:brushWake(untilTime)
    self.brushUntil=max(self.brushUntil or untilTime,untilTime)
end
function Overhang:brushBurst(kind,x,y,nx,ny,dx,dy,mass,reduced,clock)
    if reduced or not self.active or not self.drawnState or mass<=0 then return end
    local depth,normalX,normalY=lip(self,x,y,nx,ny)
    if not depth then return end
    nx,ny=normalX,normalY
    local length=max(.001,sqrt(dx*dx+dy*dy))
    local along=(dx*ny-dy*nx)/length
    local flick=(dx*nx+dy*ny)/length
    local amount=min(1,sqrt(mass))
    local count=math.floor((3+math.floor(amount*3))*self.profile.density+.5)
    if not self.particles then self:prepareBrush(true) end
    self.brushSequence=(self.brushSequence or 0)+1
    local seed=A.hash(self.drawnState.seed,self.salt+71*self.brushSequence)
    for i=1,count do
        local q,k=A.unit(seed,73*i),A.unit(seed,173*i)
        local id=(self.particleSlot or 0)%maxParticles+1
        self.particleSlot=id
        if id>self.particleCount then self.particleCount=id end
        local p=self.particles[id]
        p.kind,p.born,p.nx,p.ny,p.seed=kind,clock,nx,ny,seed
        local spread=(i-.5)/count-.5
        if kind=="snow" then
            p.life=.43+.19*q; p.reach=along*(9+11*k)+spread*11
            p.lift=(5+5*q)*(1+.23*flick); p.w=2.9+2.7*k; p.h=p.w
            p.asset=snowSpray[1+i%3]
        elseif kind=="water" then
            p.life=.28+.16*q; p.reach=along*(7+11*k)+spread*10
            p.lift=(6+6*q)*(1+.24*flick); p.w=2.5+2*k; p.h=p.w*(.97+.54*q)
            p.asset=i%2==1 and "OverDrop" or "OverBead"
        else
            p.life=.34+.17*q
            local side=along<0 and -1 or 1
            p.reach=side*(8+10*k+6*abs(along))+spread*5
            p.lift=2.1+3.2*q; p.w=5.8+3.5*k; p.h=2+1.9*q
            p.asset=sandSpray[1+i%2]
        end
        p.w,p.h=p.w*self.profile.scale,p.h*self.profile.scale
        local radius=sqrt(p.w*p.w+p.h*p.h)*.5
        local root=min(self.profile.reach-radius-.15,max(radius+.15,depth))
        p.x=x+nx*(root-depth)+ny*spread*2
        p.y=y+ny*(root-depth)-nx*spread*2
        p.q,p.alpha=q,.82+.16*amount
        self:brushWake(clock+p.life)
    end
    self.brushSpraying=true
end

local function spray(self,p,i,u,fx,put)
    local along=p.reach*u
    local outward=p.lift*4*u*(1-u)
    if p.kind=="snow" then
        along=along+1.4*math.sin(math.pi*u)*math.sin(5*u+6*p.q)
        outward=p.lift*(2*u-u*u)
    elseif p.kind=="sand" then
        along=p.reach*u*(1.55-.55*u)
    end
    local nx,ny=p.nx,p.ny
    local fall=(p.kind=="snow" and 5 or p.kind=="water" and 7 or 2)*u*u
    local x,y=p.x+ny*along+nx*outward,p.y-nx*along+ny*outward-fall
    local w,h=p.w*(1-.18*u),p.h*(1-.15*u)
    if not lip(self,x,y,nx,ny,sqrt(w*w+h*h)*.5) then return end
    if p.kind=="snow" then
        local spin=p.q*6+u*(1+2*p.q)
        nx,ny=math.cos(spin),math.sin(spin)
    else
        local vx=ny*p.reach+nx*p.lift*4*(1-2*u)
        local vy=-nx*p.reach+ny*p.lift*4*(1-2*u)-2*fall
        local speed=max(.001,sqrt(vx*vx+vy*vy))
        if p.kind=="sand" then nx,ny=-vy/speed,vx/speed
        else nx,ny=vx/speed,vy/speed end
    end
    put(self,"brushSpray",i,4,p.asset,x,y,nx,ny,w,h,fx*p.alpha*(1-u)^.67,1,.97,1,nil,nil,nil,nil,p.seed)
end

-- Each airborne slot represents one seed and flight. A fresh particle at
-- the same station can immediately appear, even during the short swat.
local airborne={flakes="snow",incoming="water",drips="water",rainOutlets="water",sand="sand",sandStrike="sand",sandBounce="sand",
    sandRibbon="sand",sandCurl="sand",sandHop="sand",sandEddy="sand"}
-- A moving curl and its trailing veil are two textures of one flight.
local offset={flakes=0,incoming=16,drips=32,sand=48,sandStrike=64,sandBounce=64,
    sandRibbon=80,sandCurl=80,sandHop=88,sandEddy=96,rainOutlets=112}
function Overhang:isSwatted(family,i,flight,seed)
    local swat=self.swats[offset[family]+i]
    return swat and swat.swatEpoch==self.brushEpoch and self.brushClock<swat.swatUntil and swat.swatFlight==flight and swat.swatSeed==seed
end
local function swat(self,family,i,r,clock)
    if not self.savedSwats then self:prepareBrush(false) end
    self.swats=self.savedSwats
    local id=offset[family]+i
    local item=self.swats[id]
    local fresh=not (item and item.swatEpoch==self.brushEpoch and clock<item.swatUntil and item.swatFlight==r.flight and item.swatSeed==r.flightSeed)
    self.swats[id]=r
    r.swatEpoch,r.swatUntil,r.swatFlight,r.swatSeed=self.brushEpoch,clock+.30,r.flight,r.flightSeed
    self:brushWake(r.swatUntil)
    r.t:Hide(); r.shown=false
    return fresh
end
function Overhang:drawBrush(clock,fx,put)
    self.brushSpraying=nil
    for i=1,self.particleCount or 0 do
        local p=self.particles[i]
        if p.born then
            local u=(clock-p.born)/p.life
            if u>=0 and u<1 then
                spray(self,p,i,u,fx,put); self.brushSpraying=true
            else p.born=false end
        end
    end
    if clock>=self.brushUntil then
        self.brushUntil,self.swats=nil,nil
        self.brushEpoch=(self.brushEpoch or 0)+1
    end
end
function Overhang:brushAnimating()
    -- The final draw retires expired spray textures and restores swatted air.
    return self.brushUntil~=nil
end
function Overhang:clearBrush()
    if self.swats then self.brushEpoch=(self.brushEpoch or 0)+1 end
    self.brushUntil,self.swats,self.brushSpraying=nil,nil,nil
    self.brushSequence,self.particleSlot=nil,nil
    if self.brushSurface then self.brushSurface:clearBrush(); self.brushSurface=nil end
    for i=1,self.particleCount or 0 do self.particles[i].born=false end
    self.particleCount=0
    for _,r in pairs(self.pool.brushSpray or empty) do
        if r.shown then r.t:Hide(); r.shown=false end
    end
end

local material={snowFront="snow",rimSnowFront="snow",dustFront="dust",waterFront="wet",bank="snow",rimSnow="snow",silt="dust",water="wet",condensate="condensation",rimCondensate="condensation",
    snowPocket="snow",snowPocketFront="snow",sandPocket="dust",sandPocketFront="dust",rainPocket="wet",rainPocketFront="wet",
    cornice="bank",toe="footSnow",frozenLipSnow="footSnow",frozenLipFront="footSnow",sandDrift="drift",sandCrest="drift",sandToe="drift",sandSlide="drift",
    sandWet="drift",sandDryRim="drift",sandWash="packetWater",sandWashPool="pool",
    feed="feed",feedIce="feed",basin="pool",glaze="pool",
    sliding="packetSnow",snowTrail="packetSnow",rill="packetWater",runnel="packetWater",lipWater="outlet",icicleTip="tipWater",overflow="drop"}
local wetSand={sandWet=true,sandFurrowWet=true}
local sandWork={{ink={},grab={}},{ink={},grab={}}}
local function collectSand(edge,id,stroke,row,x,y,xx,yy)
    if not stroke then
        stroke=sandWork[id]
        for bin in pairs(stroke.ink) do stroke.ink[bin]=nil end
        for bin in pairs(stroke.grab) do stroke.grab[bin]=nil end
        stroke.last,stroke.at,stroke.sandToe,stroke.slipMass=nil,nil,nil,nil
        stroke.edge,stroke.base,stroke.x,stroke.y=edge,row.sandBase,x,y
        stroke.dx,stroke.dy=xx-x,yy-y
        stroke.length=sqrt(stroke.dx^2+stroke.dy^2)
    end
    hitPaint(row,x,y,xx,yy,stroke)
    return stroke
end

-- The same parcel can paint several layers. Track only successful contacts
-- in reusable columns, including the separate wet patches on a sand ledge.
local names,ids,serials,patches={},{},{},{}
local function alreadyMoved(count,name,id,serial,patch)
    for i=1,count do
        if names[i]==name and ids[i]==id and serials[i]==serial and (not patch or patches[i]==patch) then return true end
    end
end
local families={"snowFront","rimSnowFront","dustFront","waterFront","bank","rimSnow","silt","water","condensate","rimCondensate","cornice","toe","frozenLipSnow","frozenLipFront","sandWet","sandDryRim","sandFurrowWet","sandFurrowRim","sandDrift","sandCrest","sandFurrowBase","sandFurrowCrest","sandToe","sandSlide","sandBerm","feed","feedIce","basin","glaze","sandWash","sandWashPool",
    "snowPocket","snowPocketFront","sandPocket","sandPocketFront","rainPocket","rainPocketFront",
    "sliding","snowTrail","runnel","rill","lipWater","icicleTip","overflow","flakes","incoming","drips","rainOutlets","sand","sandStrike","sandBounce",
    "sandRibbon","sandCurl","sandHop","sandEddy"}
local brushGeometry=A.newEdgeScratch()
local function currentLayout(self,check)
    local host,art,arcs,clip
    local ui=check and check.ui or A.inspectUI(nil,check and check.snapshot)
    if check then check.ui=ui end
    if not ui[self.key] and (self.key=="minimap" or self.key=="tracker") then host,art,arcs,clip=A.findSurface(self.key,ui,true) end
    return A.sameEdges(self.geom,A.resolveEdges(self.key,host,art,clip and clip.open or arcs,ui,nil,brushGeometry))
end
function Overhang:brush(s,surface,x0,y0,x1,y1,force,reduced,clock,check,tick)
    if not self.active or self.drawnState~=s or not self.frame:IsShown() or not A.finite(force)
        or force<=0 or force>1 or x0==x1 and y0==y1 then return false end
    if self.geom.rotating then self:guardCompass(); if self.compassUnavailable then return false end end
    local dx,dy=x1-x0,y1-y0
    local hit,seen,checked=false,0,false
    local firstStroke,secondStroke
    for _,family in ipairs(families) do
        local group=self.pool[family]
        if group then
            local instance=family=="flakes" and self.snowfallInstance
            -- Sparse pools can be allocated in a different order by earlier
            -- weather. A fixed station order gives replayed bursts the same seed.
            for i=1,table.maxn(group) do
                local r=group[i]
                -- A skipped material pass keeps its visible quad and hit area.
                local current=r and (not instance or r.effectPass==instance.pass)
                local contact=current and r.shown and r.owner:IsShown()
                    and hitPaint(r,x0,y0,x1,y1)
                if contact and self:clearQuad(r.x,r.y,r.nx,r.ny,r.w,r.h,r.owner==self.coatingFrame) then
                    if not checked then
                        -- A button, label or neighbouring bar can appear before
                        -- the next geometry bind. Only rescan on painted ink.
                        if not currentLayout(self,check) then return false end
                        checked=true
                    end
                    local kind,mass=airborne[family],nil
                    if r.sandBase and not wetSand[family] then
                        if r.routeID==1 then firstStroke=collectSand(self,1,firstStroke,r,x0,y0,x1,y1)
                        else secondStroke=collectSand(self,2,secondStroke,r,x0,y0,x1,y1) end
                    elseif kind then
                        if swat(self,family,i,r,clock) then mass=force*.15 else kind=nil end
                    else
                        local name=wetSand[family] and "drift" or material[family]
                        local site=r.brushShape and s.sites[name][i]
                        local id=r.routeID or i
                        local token=wetSand[family] and r.sandPatch or r.parcelSerial
                        local patch=wetSand[family] and token
                        if not alreadyMoved(seen,name,id,r.parcelSerial,patch) and (not site or
                            site.shape==r.brushShape and (not r.brushZone or site.zone==r.brushZone)) then
                            kind,mass=A.displace(s,self.key,"outer",name,id,force,token)
                            if kind then
                                seen=seen+1
                                names[seen],ids[seen],serials[seen],patches[seen]=name,id,r.parcelSerial,patch
                            end
                        end
                    end
                    if kind then
                        self:brushBurst(kind,x0+dx*contact,y0+dy*contact,r.brushNX or r.nx,r.brushNY or r.ny,
                            dx,dy,mass,reduced,clock)
                        hit=true
                    end
                end
            end
        end
    end
    if firstStroke or secondStroke then
        for id=1,2 do
            local stroke=firstStroke
            if id==2 then stroke=secondStroke end
            if stroke then
                local moved=A.carveFurrow(s.runoff[self.key][id],stroke,force)
                if moved then
                    stroke.base.carved=true
                    self:brushBurst("sand",x0+dx*stroke.last,y0+dy*stroke.last,
                        stroke.base.nx,stroke.base.ny,dx,dy,moved,reduced,clock)
                    hit=true
                end
            end
        end
    end
    if surface and surface.active and surface:brush(s,self,x0,y0,x1,y1,force,reduced,clock,tick,check and check.ui) then
        self.brushSurface=surface; hit=true
    end
    return hit
end
