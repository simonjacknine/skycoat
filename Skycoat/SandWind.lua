local _, A = ...
local abs, min, max = math.abs, math.min, math.max
local sin, cos, sqrt, pi = math.sin, math.cos, math.sqrt, math.pi
local floor = math.floor
local eddyOrder={minimap=0,tracker=3,player=1,target=4,actionbar=2,next=.5,nextbar=2.5,xp=3.5}
for i=2,8 do eddyOrder["actionbar"..i]=(2+i*.7)%5 end
eddyOrder.actioncapleft,eddyOrder.actioncapright=1.25,3.75
local gustOffset={0,.40,.73}
local grainOffset={0,.26,.56,.81}

-- Each lane is one continuous piece of exposed rail. A gust can die at a
-- compass gap and start on another sector on its next flight. Its moving
-- head and its wake take their own tangents from the same measured curve.
local function addLane(cache,seg)
    if seg.len<16 then return end
    local dx,dy,turn
    if seg.r then
        dx=seg.r*(cos(seg.b)-cos(seg.a))
        dy=seg.r*(sin(seg.b)-sin(seg.a))
        turn=seg.b>seg.a and -1 or 1
    else
        dx,dy=seg.x2-seg.x1,seg.y2-seg.y1
        turn=dx*seg.ny-dy*seg.nx>=0 and 1 or -1
    end
    local lane={seg=seg,dx=dx,dy=dy,turn=turn,length=seg.len}
    cache.all[#cache.all+1]=lane
    if seg.face=="top" then cache.top[#cache.top+1]=lane end
end
local function lanes(self)
    if self.sandLanes and self.sandLanes.geom==self.geom then return self.sandLanes end
    local g=self.geom
    local cache={geom=g,all={},top={},point={}}
    for _,seg in ipairs(g.groups.all) do
        if g.uiShape or seg.face~="side" or seg.len>g.width*.65 then addLane(cache,seg) end
    end
    if not g.uiShape and (self.key=="player" or self.key=="target") then
        for _,r in ipairs(self.routes) do
            if r.round then
                -- The first quadrantal arc belongs to the actual portrait
                -- bezel, before it turns down behind level/target ornaments.
                local p=r.parts[1]
                addLane(cache,{cx=p.cx,cy=p.cy,r=p.radius,a=p.angle,
                    b=p.angle+p.turn*p.length/p.radius,len=p.length,face="top"})
            end
        end
    end
    if #cache.top==0 then cache.top=cache.all end
    self.sandLanes=cache
    return cache
end

local function station(p,lane,d,wind)
    -- In a vertical layout the downward component of the wind carries dust
    -- along the side rail. A level rail follows the signed horizontal wind.
    local direction=lane.dx*wind-.25*lane.dy>=0 and 1 or -1
    local u=direction>0 and d/lane.length or 1-d/lane.length
    local seg=lane.seg
    if seg.r then
        local a=seg.a+(seg.b-seg.a)*u
        p.nx,p.ny=cos(a),sin(a)
        p.x,p.y=seg.cx+seg.r*p.nx,seg.cy+seg.r*p.ny
    else
        p.nx,p.ny=seg.nx,seg.ny
        p.x,p.y=seg.x1+lane.dx*u,seg.y1+lane.dy*u
    end
    p.facing,p.room,p.radius=direction*lane.turn,min(d,lane.length-d),seg.r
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
    local c,s=cos(angle),sin(angle)
    local halfN=(abs(s)*w+abs(c)*h)*.5
    local halfT=(abs(c)*w+abs(s)*h)*.5
    if halfT>p.room then return end
    local far=A.maxOverhang-halfN
    if p.radius then
        local outer=p.radius+A.maxOverhang
        far=sqrt(max(0,outer*outer-halfT*halfT))-p.radius-halfN
    end
    local lift=gap and min(far,halfN+gap) or 11
    if lift<halfN or lift>far then return end
    local nx,ny=p.nx,p.ny
    local vx=p.facing*ny*c+nx*s
    local vy=-p.facing*nx*c+ny*s
    local r=put(self,family,i,2,asset,p.x+nx*lift,p.y+ny*lift,
        -vy,vx,w,h,opacity,1,.97,.91,false,false,nil,flight,seed)
    if r then r.brushNX,r.brushNY=nx,ny end
end

local function selectLane(list,event)
    return list[1+floor(A.unit(event,383)*#list)]
end
local function pulse(u)
    return A.smooth(u/.15)*A.smooth((1-u)/.26)
end
local function sweep(self,put,cache,i,travel,wind,air,pressure,fx,seed)
    local density=A.smooth((air-.07-(i-1)*.34)/.17)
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
    local lane=selectLane(i==1 and cache.top or cache.all,event)
    local length=lane.length
    local maxWidth=min(36+13*q,.44*length)
    if lane.seg.r then maxWidth=min(maxWidth,lane.seg.r*.66) end
    local width=maxWidth*(.47+.53*air)*(.80+.20*sin(pi*u))
    local head=min(9.3+6.6*air+1.6*q,.46*length)
    local tailRoom=maxWidth*.93
    local free=max(0,length-tailRoom-min(.25*length,12))
    local stride=min(163,free/.66)
    local d=tailRoom+A.unit(event,557)*(free-.66*stride)+t*stride
    local variant=A.unit(event,293)<.5 and 1 or 2
    local p=cache.point
    station(p,lane,d-width*.41,wind)
    paint(self,put,p,"sandRibbon",i,"SandRibbon"..variant,width,3.8+4.4*air+.9*q,
        .050*sin(pi*u),1.1+2.6*sin(pi*u),opacity*.91,flight,seed)
    station(p,lane,d,wind)
    -- A breaking crescent rolls over its leading lip; the tail continues
    -- to lie across the upstream tangent, including on the round minimap.
    local roll=(variant==1 and 1 or -1)*(-.22+1.30*sin(pi*u*.86))
    paint(self,put,p,"sandCurl",i,"SandCurl"..variant,head,head*(.68+.12*q),
        roll,1.3+2.9*sin(pi*u),opacity,flight,seed)
end

local function grains(self,put,cache,i,travel,wind,air,pressure,fx,seed,reduced)
    local density=A.smooth((air-.06-(i-1)*.24)/.16)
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
    local lane=selectLane(cache.top,event)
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
    local p={facing=wind,room=math.huge}
    local q=A.unit(seed,419)
    if self.geom.uiShape=="round" or not self.geom.uiShape and self.key=="minimap" then
        -- Use only an enabled lee sector, also when the map adapter can see
        -- just part of the ring and cannot construct a full runoff route.
        for _,lane in ipairs(cache.all) do
            local seg=lane.seg
            if seg.r and cos((seg.a+seg.b)*.5)*wind>0 then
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
            for _,lane in ipairs(cache.top) do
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

function A.drawSandWind(self,s,fx,reduced,put)
    local air,gust=s.blow or 0,s.sandGust or 0
    if not s.sandTravel or air<.035 or gust<.007 then return end
    if s.kind~="sand" and (not s.blowSeed or not s.age or s.age>1.8) then return end
    local cache=lanes(self)
    if #cache.all==0 then return end
    cache.retiring=s.kind~="sand"
    if cache.retiring and cache.state~=s then return end
    cache.state=s
    local seed=s.blowSeed or s.seed
    local wind=s.windX
    if abs(wind)<.009 then wind=2*A.unit(seed,603)-1 end
    wind=wind<0 and -1 or 1
    local pressure=reduced and air or min(1,.24*air+.76*gust)
    local fade=s.kind=="sand" and 1 or A.smooth(1-s.age/1.8)
    fx=fx*fade
    if not reduced then
        for i=1,3 do
            sweep(self,put,cache,i,s.sandTravel,wind,air,pressure,fx,A.hash(seed,self.salt+i*137))
        end
        eddy(self,put,cache,s.sandTravel,wind,air,pressure,fx,seed)
    end
    for i=1,4 do
        grains(self,put,cache,i,s.sandTravel,wind,air,pressure,fx,A.hash(seed,self.salt+i*271),reduced)
    end
end
