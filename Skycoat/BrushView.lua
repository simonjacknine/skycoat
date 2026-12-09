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
    OverBank1="0000001c5f7fffff", OverBank2="0002036fffffffff", OverBank3="000003efffffffff",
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
local masks={}
local function appendRuns(runs,bits,row,resolution,first)
    local left
    for col=first,resolution do
        if col<resolution and math.floor(bits/2^col)%2==1 then
            left=left or col
        elseif left then
            runs[#runs+1]={left/resolution,col/resolution,row/resolution,(row+1)/resolution}
            left=nil
        end
    end
end
local function paintedRuns(asset)
    local frame=A.paletteArtwork[asset]
    if frame and frame.ink then
        -- Thin puffs and crests can leave transparent sky inside an 8x8
        -- cell. Reuse the conservative native-brush ink at full resolution.
        if not frame.brushRuns then
            local runs={}
            for i=2,#frame.ink do
                appendRuns(runs,frame.ink[i],frame.ink[1]+i-2,32,0)
            end
            frame.brushRuns=runs
        end
        return frame.brushRuns
    end
    if masks[asset] then return masks[asset] end
    local variant,stage=asset:match("^FlowFreeze(%d)(%d)$")
    local rows=frame and frame.coverage or coverage[asset] or variant and coverage["FlowPuddle"..variant]
    if not rows then return end
    local runs={}
    -- The crystal front advances from atlas-left. Preserve its bonded end.
    local first=stage and 2*tonumber(stage) or 0
    for row=0,7 do
        local bits=tonumber(rows:sub(row*2+1,row*2+2),16)
        appendRuns(runs,bits,row,8,first)
    end
    masks[asset]=runs
    return runs
end
local function hitPaint(r,x0,y0,x1,y1,stroke)
    local enter,leave=A.brushHit(x0,y0,x1,y1,r.x,r.y,r.nx,r.ny,r.w,r.h)
    if not enter then return end
    local runs=paintedRuns(r.asset)
    if not runs then return end
    local x,y=x0-r.x,y0-r.y
    local dx,dy=x1-x0,y1-y0
    local u=.5+(x*r.ny-y*r.nx)/r.w
    local v=.5-(x*r.nx+y*r.ny)/r.h
    local du,dv=(dx*r.ny-dy*r.nx)/r.w,-(dx*r.nx+dy*r.ny)/r.h
    local left,right=r.uvLeft or 0,r.uvRight or 1
    u,du=left+(right-left)*u,(right-left)*du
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
-- half-diagonal must fit wholly outside the HUD and inside its 22-unit band.
-- Runoff routes include the short turns missing from the straight metal rails.
local function projection(part,route,x,y,hintX,hintY,half)
    local length=part.len or part.length
    if not length then return end
    local radius=part.r or part.radius
    local at,d,nx,ny
    if radius then
        local ox,oy=x-part.cx,y-part.cy
        local radial=sqrt(ox*ox+oy*oy)
        if radial<.001 then return end
        local normal,turn=part.normal or 1,part.turn or 1
        nx,ny=normal*ox/radial,normal*oy/radial
        d=normal*(radial-radius)
        at=((math.atan2(oy,ox)-(part.a or part.angle))*turn%(2*math.pi))*radius
    else
        local ox,oy=x-part.x1,y-part.y1
        nx,ny=part.nx,part.ny
        d=ox*nx+oy*ny
        at=(ox*(part.x2-part.x1)+oy*(part.y2-part.y1))/length
    end
    if nx*hintX+ny*hintY<.45 or at<-.00001 or at>length+.00001 then return end
    if half then
        if d<half or d>A.maxOverhang-half then return end
    elseif d< -8 or d>A.maxOverhang+2 then return end
    if route then
        local _,_,_,_,open,room=A.runoffPoint(route,(part.from+at)/route.length)
        if not open or half and room<half then return end
    elseif half and (at<half or at>length-half) then return end
    return d,nx,ny
end
local function lip(self,x,y,nx,ny,half)
    local best,bx,by
    for _,seg in ipairs(self.geom.segments) do
        local d,xx,yy=projection(seg,nil,x,y,nx,ny,half)
        if d and (not best or abs(d)<abs(best)) then
            if half then return d end
            best,bx,by=d,xx,yy
        end
    end
    for _,route in ipairs(self.routes) do
        for _,seg in ipairs(route.parts) do
            local d,xx,yy=projection(seg,route,x,y,nx,ny,half)
            if d and (not best or abs(d)<abs(best)) then
                if half then return d end
                best,bx,by=d,xx,yy
            end
        end
    end
    return best,bx,by
end

local maxParticles=30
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
    local count=3+math.floor(amount*3)
    self.particles=self.particles or {}
    self.brushSequence=(self.brushSequence or 0)+1
    local seed=A.hash(self.drawnState.seed,self.salt+71*self.brushSequence)
    for i=1,count do
        local q,k=A.unit(seed,73*i),A.unit(seed,173*i)
        local id=(self.particleSlot or 0)%maxParticles+1
        self.particleSlot=id
        local p=self.particles[id] or {}
        self.particles[id]=p
        p.kind,p.born,p.nx,p.ny=kind,clock,nx,ny
        local spread=(i-.5)/count-.5
        if kind=="snow" then
            p.life=.43+.19*q; p.reach=along*(9+11*k)+spread*11
            p.lift=(5+5*q)*(1+.23*flick); p.w=2.9+2.7*k; p.h=p.w
            p.asset="OverFlake"..(1+i%3)
        elseif kind=="water" then
            p.life=.28+.16*q; p.reach=along*(7+11*k)+spread*10
            p.lift=(6+6*q)*(1+.24*flick); p.w=2.5+2*k; p.h=p.w*(.97+.54*q)
            p.asset=i%2==1 and "OverDrop" or "OverBead"
        else
            p.life=.34+.17*q
            local side=along<0 and -1 or 1
            p.reach=side*(8+10*k+6*abs(along))+spread*5
            p.lift=2.1+3.2*q; p.w=5.8+3.5*k; p.h=2+1.9*q
            p.asset="SandStrike"..(1+i%2)
        end
        local radius=sqrt(p.w*p.w+p.h*p.h)*.5
        local root=min(A.maxOverhang-radius-.15,max(radius+.15,depth))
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
    local vx=ny*p.reach+nx*p.lift*4*(1-2*u)
    local vy=-nx*p.reach+ny*p.lift*4*(1-2*u)-2*fall
    local speed=max(.001,sqrt(vx*vx+vy*vy))
    if p.kind=="sand" then nx,ny=-vy/speed,vx/speed
    elseif p.kind=="water" then nx,ny=vx/speed,vy/speed
    else
        local spin=p.q*6+u*(1+2*p.q)
        nx,ny=math.cos(spin),math.sin(spin)
    end
    put(self,"brushSpray",i,4,p.asset,x,y,nx,ny,w,h,fx*p.alpha*(1-u)^.67,1,.97,1)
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
    return swat and self.brushClock<swat.untilTime and swat.flight==flight and swat.seed==seed
end
local function swat(self,family,i,r,clock)
    self.swats=self.swats or {}
    local id=offset[family]+i
    local item=self.swats[id] or {}
    local fresh=not (item.untilTime and clock<item.untilTime and item.flight==r.flight and item.seed==r.flightSeed)
    self.swats[id]=item
    item.untilTime,item.flight,item.seed=clock+.30,r.flight,r.flightSeed
    self:brushWake(item.untilTime)
    r.t:Hide(); r.shown=false
    return fresh
end
function Overhang:drawBrush(clock,fx,put)
    self.brushSpraying=nil
    for i,p in ipairs(self.particles or {}) do
        if p.born then
            local u=(clock-p.born)/p.life
            if u>=0 and u<1 then
                spray(self,p,i,u,fx,put); self.brushSpraying=true
            else p.born=nil end
        end
    end
    if clock>=self.brushUntil then self.brushUntil,self.swats=nil,nil end
end
function Overhang:brushAnimating()
    -- The final draw retires expired spray textures and restores swatted air.
    return self.brushUntil~=nil
end
function Overhang:clearBrush()
    self.brushUntil,self.swats,self.brushSpraying=nil,nil,nil
    self.brushSequence,self.particleSlot=nil,nil
    if self.brushSurface then self.brushSurface:clearBrush(); self.brushSurface=nil end
    for _,p in ipairs(self.particles or {}) do p.born=nil end
    for _,r in pairs(self.pool.brushSpray or {}) do
        if r.shown then r.t:Hide(); r.shown=false end
    end
end

local material={bank="snow",bankFold="snow",rimSnow="snow",rimFold="snow",shoulderSnow="snow",shoulderFold="snow",silt="dust",water="wet",condensate="condensation",rimCondensate="condensation",
    cornice="bank",toe="footSnow",sandDrift="drift",sandCrest="drift",sandToe="drift",sandSlide="drift",
    sandWet="drift",sandDryRim="drift",sandWash="packetWater",sandWashPool="pool",
    feed="feed",feedIce="feed",basin="pool",glaze="pool",
    sliding="packetSnow",snowTrail="packetSnow",rill="packetWater",runnel="packetWater",lipWater="outlet",icicleTip="tipWater",overflow="drop"}
local wetSand={sandWet=true,sandFurrowWet=true}
local function collectSand(edge,strokes,r,x,y,xx,yy)
    local id=r.routeID
    local stroke=strokes[id]
    if not stroke then
        stroke={edge=edge,base=r.sandBase,x=x,y=y,dx=xx-x,dy=yy-y,length=sqrt((xx-x)^2+(yy-y)^2),ink={},grab={}}
        strokes[id]=stroke
    end
    hitPaint(r,x,y,xx,yy,stroke)
end
local families={"bank","bankFold","rimSnow","rimFold","shoulderSnow","shoulderFold","silt","water","condensate","rimCondensate","cornice","toe","sandWet","sandDryRim","sandFurrowWet","sandFurrowRim","sandDrift","sandCrest","sandFurrowBase","sandFurrowCrest","sandToe","sandSlide","sandBerm","feed","feedIce","basin","glaze","sandWash","sandWashPool",
    "sliding","snowTrail","runnel","rill","lipWater","icicleTip","overflow","flakes","incoming","drips","rainOutlets","sand","sandStrike","sandBounce",
    "sandRibbon","sandCurl","sandHop","sandEddy"}
local function currentLayout(self,check)
    local host,art,arcs,clip
    local ui=check and check.ui or A.inspectUI()
    if check then check.ui=ui end
    if not ui[self.key] and (self.key=="minimap" or self.key=="tracker") then host,art,arcs,clip=A.findSurface(self.key,ui) end
    return A.sameEdges(self.geom,A.resolveEdges(self.key,host,art,clip and clip.open or arcs,ui))
end
function Overhang:brush(s,surface,x0,y0,x1,y1,force,reduced,clock,check)
    if not self.active or self.drawnState~=s or not self.frame:IsShown() or not A.finite(force)
        or force<=0 or force>1 or x0==x1 and y0==y1 then return false end
    if self.geom.rotating then self:guardCompass(); if not self.active then return false end end
    local dx,dy=x1-x0,y1-y0
    local hit,seen,checked=false,nil,false
    local strokes
    for _,family in ipairs(families) do
        local group=self.pool[family]
        if group then
            -- Sparse pools can be allocated in a different order by earlier
            -- weather. A fixed station order gives replayed bursts the same seed.
            for i=1,table.maxn(group) do
                local r=group[i]
                local contact=r and r.shown and r.pass==self.pass and r.owner:IsShown() and hitPaint(r,x0,y0,x1,y1)
                if contact and self:clearQuad(r.x,r.y,r.nx,r.ny,r.w,r.h) then
                    if not checked then
                        -- A button, label or neighbouring bar can appear before
                        -- the next geometry bind. Only rescan on painted ink.
                        if not currentLayout(self,check) then return false end
                        checked=true
                    end
                    local kind,mass=airborne[family],nil
                    if r.sandBase and not wetSand[family] then
                        strokes=strokes or {}
                        collectSand(self,strokes,r,x0,y0,x1,y1)
                    elseif kind then
                        if swat(self,family,i,r,clock) then mass=force*.15 else kind=nil end
                    else
                        local name=wetSand[family] and "drift" or material[family]
                        local site=r.brushShape and s.sites[name][i]
                        local id=r.routeID or i
                        local token=wetSand[family] and r.sandPatch or r.parcelSerial
                        local source=name..":"..id..":"..(r.parcelSerial or "")
                        local tag=wetSand[family] and source..token or source
                        if not (seen and seen[tag]) and (not site or
                            site.shape==r.brushShape and (not r.brushZone or site.zone==r.brushZone)) then
                            kind,mass=A.displace(s,self.key,"outer",name,id,force,token)
                            if kind then
                                seen=seen or {}; seen[tag]=true; seen[source]=true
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
    if strokes then
        for id=1,2 do
            local stroke=strokes[id]
            if stroke then
                local moved=A.carveFurrow(s.runoff[self.key][id],stroke,force)
                if moved then
                    self:brushBurst("sand",x0+dx*stroke.last,y0+dy*stroke.last,
                        stroke.base.nx,stroke.base.ny,dx,dy,moved,reduced,clock)
                    hit=true
                end
            end
        end
    end
    if surface and surface.active and surface:brush(s,self,x0,y0,x1,y1,force,reduced,clock) then
        self.brushSurface=surface; hit=true
    end
    return hit
end
