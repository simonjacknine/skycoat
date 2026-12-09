local _, A = ...
local abs, min, max = math.abs, math.min, math.max
local sin, cos, sqrt, pi = math.sin, math.cos, math.sqrt, math.pi
local floor = math.floor
local eddyOrder={minimap=0,tracker=3,player=1,target=4,actionbar=2,next=.5,nextbar=2.5,xp=3.5}
for i=2,8 do eddyOrder["actionbar"..i]=(2+i*.7)%5 end
eddyOrder.actioncapleft,eddyOrder.actioncapright=1.25,3.75
local gustOffset={0,.40,.73}
local grainOffset={0,.26,.56,.81}
local ribbons={"SandRibbon1","SandRibbon2"}
local curls={"SandCurl1","SandCurl2"}

-- Each lane is one continuous piece of exposed rail. A gust can die at a
-- compass gap and start on another sector on its next flight. Its moving
-- head and its wake take their own tangents from the same measured curve.
local function addLane(cache,seg,face)
    local length=seg.len or seg.length
    if length<16 then return end
    local index=cache.count+1
    local lane=cache.all[index]
    if not lane then lane={}; cache.all[index]=lane end
    cache.count=index
    local invLen=seg.invLen or 1/length
    local radius=seg.r or seg.radius
    lane.length,lane.invLen,lane.radius=length,invLen,radius
    local dx,dy,turn
    if radius then
        local a=seg.a or seg.angle
        local b=seg.b or a+seg.turn*length/radius
        dx,dy=radius*(cos(b)-cos(a)),radius*(sin(b)-sin(a))
        turn=b>a and -1 or 1
        lane.cx,lane.cy,lane.a,lane.b=seg.cx,seg.cy,a,b
        lane.angleRate,lane.lee=seg.angleRate or (b-a)*invLen,cos((a+b)*.5)
    else
        dx,dy=seg.dx or seg.x2-seg.x1,seg.dy or seg.y2-seg.y1
        turn=dx*seg.ny-dy*seg.nx>=0 and 1 or -1
        lane.x1,lane.y1,lane.tx,lane.ty=seg.x1,seg.y1,seg.tx or dx*invLen,seg.ty or dy*invLen
        lane.nx,lane.ny=seg.nx,seg.ny
    end
    lane.dx,lane.dy,lane.turn=dx,dy,turn
    lane.east=dx-.25*dy>=0 and 1 or -1
    lane.west=-dx-.25*dy>=0 and 1 or -1
    if face=="top" then
        cache.topCount=cache.topCount+1
        cache.topSlots[cache.topCount]=lane
    end
end
local function point()
    return {x=0,y=0,nx=0,ny=0,facing=1,room=0,radius=false}
end
function A.prepareSandWind(self)
    local g,cache=self.geom,self.sandLanes
    if cache and cache.geom==g then return cache end
    if not cache then
        cache={all={},topSlots={},point=point(),eddyPoint=point()}
        self.sandLanes=cache
    end
    cache.geom,cache.count,cache.topCount=g,0,0
    cache.state,cache.retiring,cache.eddy,cache.eddyEvent,cache.eddyWind=false,false,false,false,0
    for _,seg in ipairs(g.groups.all) do
        if g.uiShape or seg.face~="side" or seg.len>g.width*.65 then addLane(cache,seg,seg.face) end
    end
    if not g.uiShape and (self.key=="player" or self.key=="target") then
        for _,r in ipairs(self.routes) do
            if r.round then
                -- The first quadrantal arc belongs to the actual portrait
                -- bezel, before it turns down behind level/target ornaments.
                addLane(cache,r.parts[1],"top")
            end
        end
    end
    cache.top=cache.topSlots
    if cache.topCount==0 then cache.top,cache.topCount=cache.all,cache.count end
    return cache
end

local function station(p,lane,d,wind)
    -- In a vertical layout the downward component of the wind carries dust
    -- along the side rail. A level rail follows the signed horizontal wind.
    local direction=wind>0 and lane.east or lane.west
    if lane.radius then
        local a=direction>0 and lane.a+d*lane.angleRate or lane.b-d*lane.angleRate
        p.nx,p.ny=cos(a),sin(a)
        p.x,p.y=lane.cx+lane.radius*p.nx,lane.cy+lane.radius*p.ny
    else
        local along=direction>0 and d or lane.length-d
        p.nx,p.ny=lane.nx,lane.ny
        p.x,p.y=lane.x1+lane.tx*along,lane.y1+lane.ty*along
    end
    p.facing,p.room,p.radius=direction*lane.turn,min(d,lane.length-d),lane.radius
end

-- Limit the complete rotated quad. On a circle the outer two corners of a
-- broad tangent strip lie farther from the bezel than its central normal.
-- Tangent room also reserves the entire print beside a compass cutout.
local function paint(self,put,p,family,i,asset,w,h,angle,gap,opacity,flight,seed)
    if self.sandLanes.retiring then
        local previous=self.pool[family] and self.pool[family][i]
        if not previous or previous.pass~=self.pass-1 or previous.flight~=flight
            or previous.flightSeed~=seed then return end
    end
    w,h=w*self.profile.scale,h*self.profile.scale
    local c,s=cos(angle),sin(angle)
    local halfN=(abs(s)*w+abs(c)*h)*.5
    local halfT=(abs(c)*w+abs(s)*h)*.5
    if halfT>p.room then return end
    local far=self.profile.reach-halfN
    local wanted=gap and halfN+gap*self.profile.scale or 11*self.profile.scale
    if p.radius then
        local outer=p.radius+self.profile.reach
        local available=outer*outer-halfT*halfT
        local radial=p.radius+halfN+wanted
        -- Only a quad touching the outer limit needs an exact clipped lift.
        if radial*radial>=available then far=sqrt(max(0,available))-p.radius-halfN end
    end
    local lift=gap and min(far,wanted) or wanted
    if lift<halfN or lift>far then return end
    local nx,ny=p.nx,p.ny
    local vx=p.facing*ny*c+nx*s
    local vy=-p.facing*nx*c+ny*s
    local r=put(self,family,i,2,asset,p.x+nx*lift,p.y+ny*lift,
        -vy,vx,w,h,opacity,1,.97,.91,false,false,nil,flight,seed)
    if r then r.brushNX,r.brushNY=nx,ny end
end

local function selectLane(list,count,event)
    return list[1+floor(A.unit(event,383)*count)]
end
local function pulse(u)
    return A.smooth(u/.15)*A.smooth((1-u)/.26)
end
local function sweep(self,put,cache,i,travel,wind,air,pressure,fx,seed,load)
    local density=A.smooth((load-.07-(i-1)*.34)/.17)
    if density==0 then return end
    local clock=travel+A.unit(seed,137)+gustOffset[i]
    local t=clock%1
    local flight=floor(clock)%4096
    local event=A.hash(seed,593*flight+77)
    local q=A.unit(event,941)
    -- Strong air carries the head faster, while the stretched wake survives
    -- a larger share of each passage. The phase keeps advancing across levels.
    local life=.038+.103*air+(.43+.040*q)*air*air
    if t>=life then return end
    local u=t/life
    local opacity=fx*density*pulse(u)*(.36+.61*pressure)
    if opacity<.012 then return end
    local lane=selectLane(i==1 and cache.top or cache.all,i==1 and cache.topCount or cache.count,event)
    local length=lane.length
    local maxWidth=min(36+13*q,.44*length)
    if lane.radius then maxWidth=min(maxWidth,lane.radius*.66) end
    local rise=sin(pi*u)
    local width=maxWidth*(.47+.53*air)*(.80+.20*rise)
    local head=min(9.3+6.6*air+1.6*q,.46*length)
    local tailRoom=maxWidth*.93
    local free=max(0,length-tailRoom-min(.25*length,12))
    local stride=min(163,free/.66)
    local d=tailRoom+A.unit(event,557)*(free-.66*stride)+t*stride
    local variant=A.unit(event,293)<.5 and 1 or 2
    local p=cache.point
    station(p,lane,d-width*.41,wind)
    paint(self,put,p,"sandRibbon",i,ribbons[variant],width,3.8+4.4*air+.9*q,
        .050*rise,1.1+2.6*rise,opacity*.91,flight,seed)
    station(p,lane,d,wind)
    -- A breaking crescent rolls over its leading lip; the tail continues
    -- to lie across the upstream tangent, including on the round minimap.
    local roll=(variant==1 and 1 or -1)*(-.22+1.30*sin(pi*u*.86))
    paint(self,put,p,"sandCurl",i,curls[variant],head,head*(.68+.12*q),
        roll,1.3+2.9*rise,opacity,flight,seed)
end

local function grains(self,put,cache,i,travel,wind,air,pressure,fx,seed,reduced,load)
    local density=A.smooth((load-.06-(i-1)*.24)/.16)
    if density==0 then return end
    local clock=reduced and 0 or 2*travel+A.unit(seed,307)+grainOffset[i]
    local flight=floor(clock)%8192
    local event=A.hash(seed,flight*499+17)
    local life=.19+.26*air+.28*air*air
    local u=reduced and .94 or clock%1/life
    if u>=1 then return end
    local opacity=fx*density*(reduced and .46 or pulse(u))*(.48+.50*pressure)
    if opacity<.012 then return end
    local q=A.unit(event,571)
    local lane=selectLane(cache.top,cache.topCount,event)
    local pad=min(6,lane.length*.20)
    local reach=min(38+14*q,lane.length-2*pad)*life
    local offset=pad+A.unit(event,281)*(lane.length-2*pad-reach)
    local height=(2.3+4.8*air)*(.73+.27*q)
    local along,lift,slope
    if u<.48 then
        local t=u/.48
        along,lift=.56*t,4*height*t*(1-t)
        slope=4*height*(1-2*t)/(.56*reach)
    elseif u<.78 then
        local t=(u-.48)/.30
        along,lift=.56+.30*t,1.64*height*t*(1-t)
        slope=1.64*height*(1-2*t)/(.30*reach)
    else
        -- After two progressively lower rebounds, the last few grains creep
        -- downwind along the actual rim until the packet fades.
        along,lift,slope=.86+.14*(u-.78)/.22,0,0
    end
    local p=cache.point
    station(p,lane,offset+along*reach,wind)
    local w=5.1+3.1*air+1.7*q
    paint(self,put,p,"sandHop",i,q<.5 and "SandGrains1" or "SandGrains2",
        w,w*.41,math.atan(slope),.22+lift,opacity,flight,seed)
end

local function leeAnchor(self,cache,wind,seed)
    local p=cache.eddyPoint
    p.facing,p.room=wind,math.huge
    local q=A.unit(seed,419)
    if self.geom.uiShape=="round" or not self.geom.uiShape and self.key=="minimap" then
        -- Use only an enabled lee sector, also when the map adapter can see
        -- just part of the ring and cannot construct a full runoff route.
        for i=1,cache.count do
            local lane=cache.all[i]
            if lane.radius and lane.lee*wind>0 then
                station(p,lane,lane.length*(.51+.12*q),wind)
                return p
            end
        end
    else
        for _,r in ipairs(self.routes) do
            if r.side==wind then
                local first=r.parts[1]
                -- At a rectangular frame the top rail runs into the fillet.
                -- A portrait instead exposes the rounded outboard shoulder.
                for j=0,2 do
                    local d=first.radius and first.length*(.95-.42*j)
                        or max(0,first.length-4-3*q-6*j)
                    local x,y,nx,ny,visible,room=A.runoffPoint(r,d/r.length)
                    if visible and room>=10 and A.edgeClear(self.geom,x+11*nx,y+11*ny,nx,ny,9,9) then
                        p.x,p.y,p.nx,p.ny,p.room,p.radius=x,y,nx,ny,room,first.radius
                        return p
                    end
                end
            end
        end
        if self.geom.uiShape=="segments" then
            for i=1,cache.topCount do
                local lane=cache.top[i]
                if lane.length>=24 then
                    station(p,lane,lane.length-min(14,lane.length*.5),wind)
                    if self:clearQuad(p.x+11*p.nx,p.y+11*p.ny,p.nx,p.ny,18,18) then return p end
                end
            end
        end
    end
end
local function eddy(self,put,cache,travel,wind,air,pressure,fx,seed)
    -- The five native frames occupy different time windows in one gust
    -- train. Even a strong storm leaves most corners quiet at once.
    local clock=travel*.5+A.unit(seed,1379)+eddyOrder[self.key]/5
    local t=clock%1
    local flight=floor(clock)%2048
    local event=A.hash(seed,self.salt+flight*887)
    local life=.018+.070*air+.205*air*air
    if t>=life or A.unit(event,607)>.32+.63*air then return end
    local u=t/life
    local opacity=fx*pulse(u)*(.46+.52*pressure)
    if opacity<.012 then return end
    if cache.eddyEvent~=event or cache.eddyWind~=wind then
        cache.eddy=leeAnchor(self,cache,wind,event)
        cache.eddyEvent,cache.eddyWind=event,wind
    end
    if not cache.eddy then return end
    local q=A.unit(event,823)
    local w=(11.8+3.6*air+1.1*q)*(.82+.18*sin(pi*u))
    local spin=2*pi*(q+u*(.65+.95*air))*(q<.5 and -1 or 1)
    paint(self,put,cache.eddy,"sandEddy",1,q<.5 and "SandCurl1" or "SandCurl2",
        w,w*(.68+.10*q),spin,nil,opacity,flight,event)
end

function A.drawSandWind(self,s,fx,reduced,put,plan)
    local load,gust=s.blow or 0,s.sandGust or 0
    if not s.sandTravel or load<.035 or gust<.007 then return end
    if s.kind~="sand" and (not s.blowSeed or not s.age or s.age>1.8) then return end
    local cache=self.sandLanes
    if not cache or cache.geom~=self.geom then cache=A.prepareSandWind(self) end
    if cache.count==0 then return end
    cache.retiring=s.kind~="sand"
    if cache.retiring and cache.state~=s then return end
    cache.state=s
    local seed=s.blowSeed or s.seed
    local pose=s.frozenAir or s
    local air,wind=pose.blow or 0,pose.windX
    if abs(wind)<.009 then wind=2*A.unit(seed,603)-1 end
    wind=wind<0 and -1 or 1
    local pressure=reduced and load or min(1,.24*load+.76*gust)
    local fade=s.kind=="sand" and 1 or A.smooth(1-s.age/1.8)
    fx=fx*fade
    if not reduced and (not plan or plan.air) then
        for i=1,3 do
            sweep(self,put,cache,i,s.sandTravel,wind,air,pressure,fx,A.hash(seed,self.salt+i*137),load)
        end
    end
    if not reduced and (not plan or plan.eddy) then eddy(self,put,cache,s.sandTravel,wind,air,pressure,fx,seed) end
    if not plan or plan.air then
        for i=1,4 do
            grains(self,put,cache,i,s.sandTravel,wind,air,pressure,fx,A.hash(seed,self.salt+i*271),reduced,load)
        end
    end
end
