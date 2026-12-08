local _, A = ...
local abs,min,max,sqrt=math.abs,math.min,math.max,math.sqrt
local intervals=32
local function basinSize(head,amount,route)
    local fill=sqrt(min(1,amount))
    local w,h=(head and 7 or 10)+(head and 19 or 31)*fill,(head and 1.3 or 2.3)+(head and 5 or 10)*fill
    if not head and route and route.poolHeight then
        w=min(w,route.poolRoom)
        local scale=min(1,route.poolWidth/w,route.poolHeight/h)
        return w*scale,h*scale
    end
    return w,h
end
local function measureBasin(route,g)
    local x,y,nx,ny,open,room=A.runoffPoint(route,1)
    if not open then return end
    local function fits(w,h)
        return A.edgeClear(g,x+nx*h*.5,y+ny*h*.5,nx,ny,min(w,2*room)*.5,h*.5)
    end
    local w,h=basinSize(false,0)
    local maxW,maxH=basinSize(false,1)
    if fits(maxW,maxH) then return end
    -- A native target bar can overhang the receiving lip. Measure the
    -- largest unobstructed meniscus once; even a full pool stays on its lip.
    if not fits(w,h) then maxW,maxH,w,h=w,h,0,0 end
    for i=1,10 do
        local ww,hh=(w+maxW)*.5,(h+maxH)*.5
        if fits(ww,hh) then w,h=ww,hh else maxW,maxH=ww,hh end
    end
    route.poolWidth,route.poolRoom,route.poolHeight=min(w,2*room),2*room,h
    if route.poolWidth<6 or h<1.6 then route.poolHeight=0 end
end

-- Survey each end of the actual route once. A compact lower lip may have
-- room for more depth after its width has already reached a nameplate or
-- aura. A curved bezel also limits both outer vertices to the radial band.
local shelfDepths={22,21,20,18,16,14,12,10,8,7,6,5,4,3,2,1.6}
local function depositShelf(r,g,head,reach)
    local x,y,nx,ny,open,room=A.runoffPoint(r,head and 0 or 1)
    local shelf={room=room}
    if not open then return shelf end
    local part=r.parts[head and 1 or #r.parts]
    local radius=part.radius
    local half=min(39*reach/A.maxOverhang,room)
    if not r.round then
        local endX=r.side*x
        for _,piece in ipairs(r.parts) do endX=max(endX,r.side*piece.x1,r.side*piece.x2) end
        half=min(half,endX-r.side*x)
    end
    if g.rim then
        local rim=g.rim
        half=min(half,x-rim.left,rim.right-x,abs(x-(rim.left+rim.right)*.5))
    end
    local extra=reach>A.maxOverhang and 4 or 0
    for index=1,#shelfDepths+extra do
        local h=shelfDepths[index-extra] or (reach-(index-1)*(reach-A.maxOverhang)/extra)
        local hi=half
        if radius then
            hi=min(hi,sqrt((reach-h)*(2*radius+reach+h)),sqrt(10*radius+25))
        end
        local xx,yy=x+nx*h*.5,y+ny*h*.5
        if hi>0 and not A.edgeClear(g,xx,yy,nx,ny,hi,h*.5) then
            local lo=0
            for i=1,9 do
                local mid=(lo+hi)*.5
                if A.edgeClear(g,xx,yy,nx,ny,mid,h*.5) then lo=mid else hi=mid end
            end
            hi=lo
        end
        -- Shallower rows only contribute if they allow a wider footprint.
        if hi>0 and (#shelf==0 or 2*hi>shelf[#shelf].w) then
            shelf[#shelf+1]={w=2*hi,h=h}
        end
    end
    return shelf
end

local function fittedDeposit(shelf,w,h,slope)
    local width,height,area=0,0,0
    for _,limit in ipairs(shelf) do
        local ww=min(w,limit.w)
        local hh=min(h,limit.h,ww*slope)
        if ww*hh>area then width,height,area=ww,hh,ww*hh end
    end
    return width,height
end

local function measureColumn(r,g,x,y,nx,ny,open,room,hooks)
    r.pendantScale=nil
    -- A button covering this outlet catches the runoff on its own lower rim.
    -- Its protected rectangle remains in the final quad check.
    for _,lip in ipairs(g.mapLips or {}) do
        if x>=lip.left and x<=lip.right and y>=lip.bottom and y<=lip.top then
            x,y=(lip.left+lip.right)*.5,lip.bottom-.05
            nx,ny,open,room=0,-1,true,(lip.right-lip.left)*.23
            break
        end
    end
    if not open or ny>=0 then return end
    x,y=x+3.5*nx,y+.45*ny
    if hooks then
        for _,old in ipairs(hooks) do
            if abs(old.pendantX-x)<13 then return end
        end
    end
    -- Reserve a vertical column for the entire bead, tip and falling drop.
    -- A protected row below the tracker can leave too little height even
    -- though there is room for a wide, shallow pool on the same metal.
    local function fits(scale)
        local half=10.7*scale
        return 4*scale<=room and A.edgeClear(g,x,y-half,0,-1,4*scale,half)
    end
    local low,high=0,1
    if fits(1) then low=1 else
        for i=1,10 do
            local mid=.5*(low+high)
            if fits(mid) then low=mid else high=mid end
        end
    end
    if low>=.14 then
        r.pendantX,r.pendantY,r.pendantScale=x,y,low
        r.pendantNX,r.pendantNY,r.pendantRoom=nx,ny,room
        -- Survey the entire falling column once. Gapped third-party rails
        -- retain their bounded sector, even when the space below looks free.
        local short=21.4*low
        local far=(g.uiShape=="round" or g.uiShape=="segments") and short or A.iceFallDepth*low
        if not A.edgeClear(g,x,y-far*.5,0,-1,4*low,far*.5) then
            local near=short
            for i=1,9 do
                local mid=(near+far)*.5
                if A.edgeClear(g,x,y-mid*.5,0,-1,4*low,mid*.5) then near=mid else far=mid end
            end
            far=near
        end
        r.pendantDepth=far
    end
end

-- Each hook owns a full clear falling column. Split the measured hooks
-- between the three possible icicles so two generations can never overlap
-- a neighbour that is still growing or falling.
local function pendantHooks(r,g,middle)
    local hooks={}
    r.pendantHooks=hooks
    if r.pendantScale then hooks[1]=r end
    local anchorX,anchorY=A.runoffPoint(r,1)
    local column={}
    local function try(x,y,nx,ny,open,room)
        if not open or ny>=-.15 or (x-middle)*r.side<6
            or abs(x-anchorX)>135 or abs(y-anchorY)>max(15,g.height*.25) then return end
        measureColumn(column,g,x,y,nx,ny,open,room,hooks)
        if not column.pendantScale or column.pendantScale<.30 then return end
        hooks[#hooks+1]=column
        column={}
    end
    -- Alternate hooks on the return itself handle curved portrait bezels
    -- and compact bars. Wide lower rails also have room farther inboard.
    for i=1,5 do try(A.runoffPoint(r,1-i*.055)) end
    if g.groups and g.groups.bottom and g.groups.bottom[1] then
        for i=1,28 do
            if #hooks>=9 then break end
            local u=(i-.5)/28
            local x,y,nx,ny,width,room=A.edgePoint(g,"bottom",r.side<0 and u or 1-u,32)
            if x then try(x,y,nx,ny,true,min(width*.5,room or math.huge)) end
        end
    end
    r.iceLanes=min(3,max(1,#hooks-1))
    r.hooksPerIcicle=math.floor(#hooks/r.iceLanes)
    r.spareHooks=#hooks%r.iceLanes
end
local function pendantColumn(r,c,cycle,lane)
    local hooks=r.pendantHooks
    if lane>r.iceLanes or #hooks==0 then return end
    local first=1+(lane-1)*r.hooksPerIcicle+min(lane-1,r.spareHooks)
    local count=r.hooksPerIcicle+(lane<=r.spareHooks and 1 or 0)
    if count==1 or not cycle or cycle==0 then return hooks[first] end
    -- Consecutive generations draw from disjoint sets of hooks, with a
    -- seeded choice inside the set. A lone free outlet remains usable.
    local parity=(cycle+math.floor(A.unit(c.site,419)*2))%2
    local choices=math.ceil((count-parity)/2)
    return hooks[first+parity+2*math.floor(A.unit(c.site,cycle*59)*choices)]
end

function A.measureDepositShelves(routes,g,reach)
    for _,r in ipairs(routes) do
        r.headShelf,r.footShelf=depositShelf(r,g,true,reach),depositShelf(r,g,false,reach)
        if r.snowRoute then
            r.snowRoute.headShelf=depositShelf(r.snowRoute,g,true,reach)
            r.snowRoute.footShelf=depositShelf(r.snowRoute,g,false,reach)
        end
    end
end

-- A parcel spends more time on a nearly level lip than on a vertical wall.
-- Integrate local slope over the measured contour once per actual rebind.
-- The water then follows the analytic contour even between these samples.
function A.measureRunoff(key,routes,g,reach)
    A.measureDepositShelves(routes,g,reach or A.maxOverhang)
    local times={uiShape=g.uiShape}
    for _,r in ipairs(routes) do
        local clock={0}
        local x,y=A.runoffPoint(r,0)
        local elapsed=0
        for i=1,intervals do
            local xx,yy=A.runoffPoint(r,i/intervals)
            local dx,dy=xx-x,yy-y
            local length=sqrt(dx*dx+dy*dy)
            local slope=max(0,-dy/max(.001,length))
            elapsed=elapsed+length/(16+47*sqrt(slope))
            clock[i+1]=elapsed
            x,y=xx,yy
        end
        r.travel=clock; r.travelEnd=elapsed
        times[r.id]=min(15,max(1.05,elapsed))
        measureBasin(r,g)
        measureColumn(r,g,A.runoffPoint(r,1))
    end
    local middle=0
    if routes[2] then
        middle=(A.runoffPoint(routes[1],1)+A.runoffPoint(routes[2],1))*.5
    end
    for _,r in ipairs(routes) do pendantHooks(r,g,middle) end
    A.recordRunoffTimes(key,times)
end

-- Lay short tangent strips on the actual metal. A portrait needs finer strips
-- than a straight nine-slice rail. The two measured corner routes fill the
-- exposed returns between rails and stop at sculpture or compass cutouts.
local function metalRail(unit,seg)
    return seg.len and seg.len>1 and (not unit or seg.face=="side" or seg.face=="bottom" and seg.len>45)
end
local function onRail(g,unit,x,y,nx,ny)
    for _,seg in ipairs(g.segments) do
        if not seg.r and metalRail(unit,seg) and nx*seg.nx+ny*seg.ny>.92 then
            local dx,dy=x-seg.x1,y-seg.y1
            local along=(dx*(seg.x2-seg.x1)+dy*(seg.y2-seg.y1))/seg.len
            if along>=-1 and along<=seg.len+1 and abs(dx*seg.nx+dy*seg.ny)<3 then return true end
        end
    end
end

local contactInsets={1.85,1.45,1.20,1.00,.70,.42}
local function contactStrip(g,rows,x,y,nx,ny,w)
    if w<1 then return end
    -- One uninterrupted strip covers a clear silver rail. Narrow the inboard
    -- side to the measured clearance beside bars and their button padding.
    -- Only a partly obstructed rail needs to be divided into shorter pieces.
    local outside=.22
    for _,inset in ipairs(contactInsets) do
        local h=inset+outside
        local offset=(outside-inset)*.5
        local cx,cy=x+nx*offset,y+ny*offset
        if A.edgeClear(g,cx,cy,nx,ny,w*.5,h*.5) then
            local last=rows[#rows]
            if last and last.nx==nx and last.ny==ny and last.h==h then
                local dx,dy=cx-last.x,cy-last.y
                if abs(dx*nx+dy*ny)<.00001 and abs(abs(dx*ny-dy*nx)-(last.w+w)*.5)<.00001 then
                    last.x=last.x+dx*w/(last.w+w); last.y=last.y+dy*w/(last.w+w)
                    last.w=last.w+w
                    return
                end
            end
            rows[#rows+1]={x=cx,y=cy,nx=nx,ny=ny,w=w,h=h}
            return
        end
    end
    if w<=4 then return end
    local delta=w*.25
    contactStrip(g,rows,x-ny*delta,y+nx*delta,nx,ny,w*.5)
    contactStrip(g,rows,x+ny*delta,y-nx*delta,nx,ny,w*.5)
end
function A.heatStrokes(key,g,routes)
    local rows,contacts={},{}
    local function add(x,y,nx,ny,w)
        -- Fit the two small exposed flanks beside a portrait ornament or a
        -- gryphon. Checking the hottest footprint here keeps their ends still.
        local offset=g.uiShape and 2.8 or 2.4
        while w>=1 and not A.edgeClear(g,x+nx*offset,y+ny*offset,nx,ny,w*.5,2.8) do w=w*.5 end
        if w>=1 then
            rows[#rows+1]={x=x,y=y,nx=nx,ny=ny,w=w,
                shade=.78+.10*math.cos(.034*x+.041*y)+.06*abs(nx)}
        end
    end
    local unit=not g.uiShape and (key=="player" or key=="target")
    local foreground=unit or not g.uiShape and key=="actionbar"
    for _,seg in ipairs(g.segments) do
        -- Above the unit name the broad dark region is backing. The visible
        -- metal is the portrait ring, the side wall and the lower power bezel.
        if metalRail(unit,seg) then
            if foreground and not seg.r then
                contactStrip(g,contacts,(seg.x1+seg.x2)*.5,(seg.y1+seg.y2)*.5,seg.nx,seg.ny,seg.len)
            end
            local n=min(40,math.ceil(seg.len/(seg.r and 14 or 23)))
            for i=1,n do
                local u=(i-.5)/n
                local width=seg.len/n-.22
                if seg.r then
                    local a=seg.a+(seg.b-seg.a)*u
                    local nx,ny=math.cos(a),math.sin(a)
                    add(seg.cx+nx*seg.r,seg.cy+ny*seg.r,nx,ny,width)
                else
                    local x=seg.x1+(seg.x2-seg.x1)*u
                    local y=seg.y1+(seg.y2-seg.y1)*u
                    if not g.uiShape and key=="tracker" then
                        -- The inner edge of the high-contrast tracker rails.
                        local primary=g.anchorAtlas=="ui-questtracker-primary-objective-header"
                        y=seg.ny>0 and g.height*(primary and .33 or .40) or -g.height*(primary and .35 or .32)
                    end
                    add(x,y,seg.nx,seg.ny,width)
                end
            end
        end
    end
    if g.uiShape or key=="minimap" then return rows,contacts end
    for _,r in ipairs(routes) do
        for _,part in ipairs(r.parts) do
            local spacing=part.radius and min(9,sqrt(.68*part.radius)) or 19
            local n=math.ceil(part.length/spacing)
            for i=1,n do
                local p=(part.from+(i-.5)*part.length/n)/r.length
                local x,y,nx,ny,visible,room=A.runoffPoint(r,p)
                if visible and not (unit and not r.round and ny>.65) and not onRail(g,unit,x,y,nx,ny) then
                    local width=min(part.length/n,2*room)
                    add(x,y,nx,ny,width)
                    if foreground then contactStrip(g,contacts,x,y,nx,ny,width) end
                end
            end
        end
    end
    return rows,contacts
end

local function position(r,progress)
    local clock=r.travel
    local target=min(1,max(0,progress))*r.travelEnd
    local lo,hi=1,intervals+1
    while hi-lo>1 do
        local mid=math.floor((hi+lo)/2)
        if clock[mid]<=target then lo=mid else hi=mid end
    end
    return (lo-1+(target-clock[lo])/max(.000001,clock[hi]-clock[lo]))/intervals
end

-- The returned clearance ends at compass markers and geometric gaps. The
-- renderer subsequently checks the entire oriented quad against native UI.
local function onEdge(self,put,r,p,family,index,layer,asset,w,h,lift,alpha,red,green,blue,add,pose,seed)
    if alpha<.007 then return end
    local x,y,nx,ny,visible,room=A.runoffPoint(r,p)
    if not visible then return end
    w=min(w,room and 2*room or w)
    if w<1.6 then return end
    local offset=min(self.profile.reach-h,max(0,lift))+h*.5
    x,y=x+nx*offset,y+ny*offset
    if pose then
        if not self:clearQuad(x,y,nx,ny,w,h) then return end
        pose.x,pose.y,pose.nx,pose.ny,pose.w,pose.h=x,y,nx,ny,w,h
        pose.alpha,pose.flip,pose.pass=alpha,r.side<0,self.pass
        return pose
    end
    return put(self,family,index,layer,asset,x,y,nx,ny,w,h,alpha,red,green,blue,add,r.side<0,nil,nil,seed)
end

local freezeStages={
    {"FlowPuddle1","FlowFreeze11","FlowFreeze12","FlowFreeze13","FlowLens1"},
    {"FlowPuddle2","FlowFreeze21","FlowFreeze22","FlowFreeze23","FlowLens2"},
}
local function bankSize(m)
    return 10+43*m^.62,1.6+16*m^.72
end
local function toeSize(m)
    return 8+26*sqrt(m),2+7*sqrt(m)
end
local function snowSize(self,r,head,amount)
    local w,h
    if head then w,h=bankSize(amount) else w,h=toeSize(amount) end
    local scale=self.profile.scale
    if self.geom.portraitRim then
        -- A 60-unit medallion holds a shallow cap. Even heavy snow must
        -- retain the two slopes and the narrow receiver beside the bars.
        local gain=1.12*scale
        w=min(head and 13.5 or 15,w*.70)*gain
        h=min(head and 6.8 or 6,h*.56)*gain
        return fittedDeposit(head and r.headShelf or r.footShelf,w,h,.65)
    end
    w,h=w*1.32*scale,h*1.70*scale
    return fittedDeposit(head and r.headShelf or r.footShelf,w,h,.77)
end
local function poolSize(self,r,head,amount)
    local scale=self.profile.scale
    local w,h=basinSize(head,amount,r)
    if h==0 then return 0,0 end
    local shelf=head and r.headShelf or r.footShelf
    w,h=basinSize(head,amount)
    w,h=w*1.52*scale,h*1.64*scale
    return fittedDeposit(shelf,w,h,.54)
end
local function ringSlice(self,put,r,pose,family,slot,asset,alpha,a,b,serial)
    if b<=a or alpha<.007 then return end
    -- a,b are atlas coordinates. Mirror their positions as well as their UV
    -- on a left-hand route so the ice front remains on its painted side.
    local from,to=a,b
    if pose.flip then from,to=1-b,1-a end
    local along=pose.w*((from+to)*.5-.5)
    local q=put(self,family,slot,2,asset,pose.x+pose.ny*along,pose.y-pose.nx*along,
        pose.nx,pose.ny,pose.w*(to-from),pose.h,alpha,.98,.99,1,false,pose.flip,nil,nil,nil,from,to)
    if q then q.routeID,q.parcelSerial,q.rippleBasin=r.id,serial,pose end
end
local function drawWaves(self,put,r,c,pose,variant,fx)
    local left,right,mix,open=A.poolRippleSurface(c)
    if not left then return end
    for i,event in ipairs(c.ripples) do
        local t=event.age/A.poolRingLife
        local phase=min(3,3.8*t)
        local stage=math.floor(phase)
        local nextWeight=phase-stage
        local cover=fx*event.strength*open*(1-.35*t)*(1-A.smooth((t-.67)/.33))
        local slot=(r.id-1)*2+i
        for offset=0,1 do
            local alpha=cover*(offset==0 and 1-nextWeight or nextWeight)
            if alpha>=.007 then
                local asset="PoolRing"..variant..(1+stage+offset)
                local family=offset==0 and "poolRing" or "poolRingNext"
                ringSlice(self,put,r,pose,family,slot,asset,alpha,right,1,event.serial)
                -- In a crossfade between two FlowFreeze plates only the
                -- receding liquid share reflects on the advancing strip.
                ringSlice(self,put,r,pose,family,slot+4,asset,alpha*(1-mix),left,right,event.serial)
            end
        end
    end
end
local function basin(self,put,route,c,p,head,fx)
    local liquid=head and c.feed or c.pool
    local ice=head and c.headIce or c.glaze
    local amount=liquid+ice
    if amount<.004 then return end
    local variant=1+math.floor(A.unit(head and c.site or c.poolSeed,613)*2)
    local width,height=poolSize(self,route,head,amount)
    if not head and c.glaze>0 then
        -- Frozen water lies against the lower metal. Keep the hanging
        -- crystal distinct from the flattened pool even at immersive density.
        height=height*(1-.68*(self.snowPack or 0)*ice/amount)
    end
    if height==0 then return end
    local cover=fx*min(.98,.11+1.23*sqrt(amount))
    -- The ice line advances out from the cold metal into the original water
    -- footprint. Interpolate adjacent masks so the front also recedes on thaw.
    local phase=min(4,4*ice/amount)
    local stage=min(3,math.floor(phase))
    local upper=cover*(phase-stage)
    local lower=(cover-upper)/max(.001,1-upper)
    local assets=freezeStages[variant]
    local base=onEdge(self,put,route,p,head and "feed" or "basin",route.id,-1,assets[stage+1],
        width,height,0,lower,.90,.97,1)
    local front=onEdge(self,put,route,p,head and "feedIce" or "glaze",route.id,0,assets[stage+2],
        width,height,0,upper,.90,.97,1)
    if not head and ice>0 and self.snowPack>0 and c.footSnow>.005 then
        local snow=min(1,c.footSnow*3)*self.snowPack
        local cap=onEdge(self,put,route,p,"frozenLipSnow",route.id,0,"OverBank"..variant,
            width*.88,height*(1+.35*snow),0,cover*snow*ice/amount,.94,.96,1,nil,nil,c.poolSeed or c.site)
        if cap then self:frontDeposit("frozenLipFront",route.id,cap,"SnowLip"..variant,1.2+4*snow,cap.w,cap.alpha) end
    end
    if not head and c.poolSediment>0 and liquid>.003 then
        local pigment=min(1,3*c.poolSediment/amount)
        onEdge(self,put,route,p,"sandWashPool",route.id,1,"SandWashPool"..variant,
            width,height,0,cover*pigment*liquid/amount,1,.97,.90)
    end
    if not head then route.poolPose,route.poolVariant=base or front,variant end
end

local function vaporAt(self,r,p,family,index,seed,width,depth,rate,fx)
    local x,y,nx,ny,visible,room=A.runoffPoint(r,p)
    if visible then
        return self:vapor(family,index,seed,x,y,nx,ny,min(width,2*room),depth,room,r.side,rate,fx)
    end
end
local function basinVapor(self,r,c,head,fx)
    local rate=c[head and "headSteam" or "footSteam"]
    if not rate or rate<.001 then return end
    local amount=head and c.feed+c.headIce or c.pool+c.glaze
    local w,h=poolSize(self,r,head,amount)
    local sw,sh
    if head and c.bank>.003 then sw,sh=snowSize(self,r.snowRoute or r,true,min(1,c.bank))
    elseif not head and c.footSnow>.005 then sw,sh=snowSize(self,r.snowRoute or r,false,min(1,c.footSnow)) end
    if sh and sh>h then w,h,r=sw,sh,r.snowRoute or r end
    vaporAt(self,r,head and 0 or 1,head and "headSteam" or "footSteam",r.id,c.site,w,h,rate,fx)
end

local deepToeHeights={16,14,12,10,8,6,4}
local deepCrestHeights={21.8,21,20,18,16,14,12,10,8,6,4}
local deepApronHeights={9,7,6,4,2}
local function sandShelf(self,r,d,width,heights)
    local x,y,nx,ny,visible,room=A.runoffPoint(r,d/r.length)
    if not visible then return 0,0 end
    local part=r.parts[1]
    local radius=part.radius
    local half=min(width*.5,room)
    if radius then
        -- A long, straight foot would float clear of a small portrait ring.
        -- Keep the far ends of the contact within two units of the gilt.
        half=min(half,sqrt(4*radius+4))
    else
        half=min(half,part.length-d)
        local rim=self.geom.rim
        if rim then half=min(half,abs(x-(rim.left+rim.right)*.5)) end
    end
    local bestWidth,bestHeight=0,0
    for _,base in ipairs(heights) do
        local height=min(self.profile.reach,base*self.profile.scale)
        local lo,hi=0,half
        if radius then
            -- The two outer vertices must also fit inside the circular band.
            hi=min(hi,sqrt((self.profile.reach-height)*(2*radius+self.profile.reach+height)))
        end
        local cx,cy=x+nx*height*.5,y+ny*height*.5
        if A.edgeClear(self.geom,cx,cy,nx,ny,hi,height*.5) then
            lo=hi
        else
            for i=1,7 do
                local w=(lo+hi)*.5
                if A.edgeClear(self.geom,cx,cy,nx,ny,w,height*.5) then lo=w else hi=w end
            end
        end
        if 2*lo>=3 and 2*lo*height>bestWidth*bestHeight then bestWidth,bestHeight=2*lo,height end
    end
    return bestWidth,bestHeight
end
local function measureSand(self,r)
    local scale=self.profile.scale
    r.sandTier=self.effectTier
    r.crestWidth,r.sandToeP=0,nil
    r.driftWidth,r.driftHeight=sandShelf(self,r,0,76*scale,deepToeHeights)
    if r.driftWidth<3 then return end
    -- Move toward the shoulder if an ornament pinches the crest. Each bank
    -- keeps these measured contacts until the actual layout changes.
    local part=r.parts[1]
    local d=min(7,.13*r.driftWidth,.4*part.length)
    local width=min(52*scale,.77*r.driftWidth)
    r.crestWidth,r.crestHeight=sandShelf(self,r,d,width,deepCrestHeights)
    while d>1 and r.crestWidth<.82*width do
        d=d*.5
        r.crestWidth,r.crestHeight=sandShelf(self,r,d,width,deepCrestHeights)
    end
    r.crestP=d/r.length
    if r.crestWidth<3 then return end
    -- The foot is on the first piece of the same upper ledge, well before
    -- the water outlet. Keep the whole slide on this side of a covered gap.
    local stop=min(.81*part.length,d+3+.64*r.crestWidth)
    for _,cut in ipairs(r.covered) do
        if cut[1]>=d then stop=min(stop,cut[1]); break end
    end
    if r.sectors then
        for _,sector in ipairs(r.sectors) do
            if d>=sector[1] and d<=sector[2] then stop=min(stop,sector[2]); break end
        end
    end
    width=min(32*scale,.65*r.driftWidth)
    while stop>d+.65 do
        local w,h=sandShelf(self,r,stop,width,deepApronHeights)
        if w>=min(6,width*.55) then
            r.sandToeP,r.sandToeWidth,r.sandToeHeight=stop/r.length,w,h
            return
        end
        stop=stop-1
    end
end
local function rollingSand(self,put,r,c,variant,cw,ch,fx)
    local start=min(r.sandToeP-.5/r.length,r.crestP+(variant==1 and .24 or .14)*cw/r.length)
    local u=c.slipP*(.58+.42*c.slipP)
    local p=start+(r.sandToeP-start)*u
    local grain=sqrt(min(1,c.slipMass/.13))
    local w,h=4+9*grain,1.8+3.1*grain
    local part=r.parts[1]
    if not part.radius then w=min(w,2*(part.length-p*r.length)) end
    local lift=.7*ch*(1-u)+.6*u
    if part.radius then
        -- All four vertices of the moving packet must clear the ring, even
        -- when the notch begins near the upper limit of the 22-unit band.
        local outer=part.radius+self.profile.reach
        lift=min(lift,sqrt(outer*outer-w*w*.25)-part.radius-h)
    end
    local q=onEdge(self,put,r,p,"sandSlide",r.id,1,"SandGrains"..variant,w,h,max(0,lift),
        fx*min(1,3.8*sqrt(c.slipMass)),1,.96,.85)
    if q then q.sandBase,q.sandShare,q.routeID=r.sandBase,"slipMass",r.id end
end
local slices={sandDrift="sandFurrowBase",sandCrest="sandFurrowCrest",sandWet="sandFurrowWet",sandDryRim="sandFurrowRim"}
local function sandFace(self,put,r,c,pose,family,slot,layer,asset,alpha,green,blue,patch)
    local base=r.sandBase
    if not c.furrow then
        local q=put(self,family,slot,layer,asset,pose.x,pose.y,pose.nx,pose.ny,pose.w,pose.h,alpha,1,green,blue,false,pose.flip)
        if q then q.sandBase,q.routeID,q.sandPatch,q.crestFace=base,r.id,patch,family=="sandCrest" end
        return q
    end
    -- All layers sample the same cut on the base ledge, including a narrower
    -- crest on its own tangent and the bonded patches painted into the toe.
    local nx,ny,w,h=pose.nx,pose.ny,pose.w,pose.h
    local x,y=pose.x-nx*h*.5,pose.y-ny*h*.5
    local a=A.sandAlong(base,x-ny*w*.5,y+nx*w*.5)
    local b=A.sandAlong(base,x+ny*w*.5,y-nx*w*.5)
    local bins=A.furrowBins
    local start,last,index,depth=0,0,1,nil
    -- Adjacent intact columns share a single original atlas rectangle.
    for i=1,bins+1 do
        local stop=i>=bins and 1 or max(0,min(1,(i/bins-a)/max(.000001,b-a)))
        if stop>last or i>bins then
            local level=i<=bins and 1-min(.92,c.furrow.cuts[i]/base.column*base.dryShare) or nil
            if depth and level~=depth then
                local d=w*((start+last)*.5-.5)
                local hh=h*depth
                local q=put(self,slices[family],(slot-1)*bins+index,layer,asset,
                    x+ny*d+nx*hh*.5,y-nx*d+ny*hh*.5,nx,ny,w*(last-start),hh,
                    alpha,1,green,blue,false,pose.flip,nil,nil,nil,start,last)
                if q then q.sandBase,q.routeID,q.sandPatch,q.crestFace=base,r.id,patch,family=="sandCrest" end
            end
            if level~=depth then start,index,depth=last,i,level end
            last=stop
        end
    end
    return true
end
local function sandBerms(self,put,r,c,base,variant,fx)
    local f=c.furrow
    for i=1,A.furrowBins do
        local amount=f.piles[i]
        if amount>.00004 then
            local fill=min(1,sqrt(amount/.24))
            local w,h=2.2+14*fill,1.3+12*fill
            w,h=w*self.profile.scale,h*1.35*self.profile.scale
            for attempt=1,7 do
                local x,y,nx,ny=A.bermPose(self,base,f.peaks[i],w,h)
                if x then
                    local q=put(self,"sandBerm",(r.id-1)*A.furrowBins+i,1,"SandDrift"..variant,
                        x,y,nx,ny,w,h,fx*min(.98,1.2*sqrt(amount/.065)),1,.95,.83,false,r.side<0)
                    if q then q.sandBase,q.sandPile,q.routeID=base,i,r.id end
                    break
                end
                w,h=max(2.4,w*.63),max(2,h*.67)
            end
        end
    end
end
local function sandPatches(self,put,r,c,base,variant)
    if c.sandWet[1]+c.sandWet[2]+c.sandRim[1]+c.sandRim[2]==0 then return end
    local body=max(.00001,c.drift-c.sandToe-c.slipMass)
    for i=1,2 do
        local capacity=body*A.sandPatchShare[i]
        local slot=(r.id-1)*2+i
        local suffix=variant..i
        if c.sandWet[i]>0 then
            local depth=min(1,1.42*sqrt(c.sandWet[i]/capacity))
            sandFace(self,put,r,c,base,"sandWet",slot,0,"SandWet"..suffix,base.alpha*depth,.98,.92,i)
        end
        if c.sandRim[i]>0 then
            local line=min(1,2.25*sqrt(c.sandRim[i]/capacity))
            sandFace(self,put,r,c,base,"sandDryRim",slot,0,"SandDryRim"..suffix,base.alpha*line,.97,.93,i)
        end
    end
end
local function sandDrift(self,put,r,c,fx,reduced)
    r.slideVariant=nil
    if c.drift<.002 then return end
    if not r.driftWidth or r.sandTier~=self.effectTier then measureSand(self,r) end
    if r.driftWidth<3 then return end
    local seed=c.driftSeed or c.site
    local variant=1+math.floor(A.unit(seed,421)*2)
    -- Restore only the outline of the missing bite for sizing the cut art.
    -- This keeps the intact shoulder still at the instant its lee face fails.
    local amount=min(c.drift,max(0,c.drift-c.sandToe-c.slipMass)+c.slipScar)
    local q=A.unit(seed,861)
    local ridge=A.smooth((amount-.26)/.53)
    local wide=1.25*self.profile.scale
    local deep=(1.10+.47*ridge)*self.profile.scale
    local w=min(r.driftWidth,(8+32*amount^.66+23*ridge)*(.89+.14*q)*wide)
    local h=min(r.driftHeight,1+w*.36*deep,(1.1+10.2*amount^.75)*(.94+.1*q)*deep)
    local cw=min(r.crestWidth,w*(.45+.22*ridge))
    local ch=min(r.crestHeight or 0,1+.70*cw*deep,h*(.88+.97*ridge)+.6*ridge)
    if amount>=.002 then
        r.sandBase=r.sandBase or {}
        local alpha=fx*min(.98,1.26*sqrt(amount))
        local base=onEdge(self,put,r,0,"sandDrift",r.id,-2,"SandDrift"..variant,w,h,0,
            alpha,1,.97,.89,false,r.sandBase)
        if not base then return end
        local part=r.parts[1]
        base.radius,base.cx,base.cy,base.side,base.length=part.radius,part.cx,part.cy,r.side,part.length
        if r.sectors and not base.sector then
            for _,seg in ipairs(self.geom.groups.top) do
                if seg.r and math.cos((seg.a+seg.b)*.5)*r.side>0 then base.sector=seg; break end
            end
        end
        if c.furrow then
            base.column=A.furrowColumn(c)
            base.dryShare=max(0,1-(c.sandWet[1]+c.sandWet[2])/max(.000001,c.drift-c.sandToe-c.slipMass))
        end
        sandFace(self,put,r,c,base,"sandDrift",r.id,-2,"SandDrift"..variant,alpha,.97,.89)
        sandPatches(self,put,r,c,base,variant)
        if c.furrow then sandBerms(self,put,r,c,base,variant,fx) end
    end
    if r.crestWidth<3 then return end
    if r.sandToeP and c.sandToe>.001 then
        local fill=sqrt(min(1,c.sandToe/.18))
        local tw=min(r.sandToeWidth,(4+19*fill)*wide)
        local th=min(r.sandToeHeight,(.8+5.4*fill)*deep,.48*tw)
        local toe=onEdge(self,put,r,r.sandToeP,"sandToe",r.id,-1,"SandDrift"..(3-variant),tw,th,0,
            fx*min(.97,4*sqrt(c.sandToe)),1,.96,.87)
        if toe then toe.sandBase,toe.sandShare,toe.routeID=r.sandBase,"sandToe",r.id end
    end
    if ridge<.007 then return end
    local cut=c.slipScar>max(.004,.035*amount)
    r.sandCrestPose=r.sandCrestPose or {}
    local asset=(cut and "SandCrestCut" or "SandCrest")..variant
    local alpha=fx*min(.98,1.45*ridge)
    local crest=onEdge(self,put,r,r.crestP,"sandCrest",r.id,-1,asset,cw,ch,0,alpha,1,.98,.92,false,r.sandCrestPose)
    if crest then sandFace(self,put,r,c,crest,"sandCrest",r.id,-1,asset,alpha,.98,.92) end
    if crest and r.sandToeP then r.slideVariant,r.slideWidth,r.slideHeight=variant,cw,ch end
end
local function deposits(self,put,r,c,s,l,fx,reduced,loop)
    local id=r.id
    local snowRoute=r.snowRoute or r
    sandDrift(self,put,r,c,fx,reduced)
    local v=1+math.floor(A.unit(c.bankSeed,77)*3)
    local m=min(1,c.bank)
    if m>.003 then
        local w,h=snowSize(self,snowRoute,true,m)
        onEdge(self,put,snowRoute,0,"cornice",id,0,"FlowDrift"..v,w,h,0,fx*min(1,.11+1.43*sqrt(m)),
            .85+.15*l.sun,.91+.08*l.sun,1)
        onEdge(self,put,snowRoute,0,"driftGlint",id,2,"OverGlint",w*.36,h*.34,h*.38,
            fx*m*l.sun*.32,1,.95,.78)
    end
    if c.footSnow>.005 then
        local snow=min(1,c.footSnow)
        local w,h=snowSize(self,snowRoute,false,snow)
        local toeVariant=1+math.floor(A.unit(c.site,77)*2)
        onEdge(self,put,snowRoute,1,"toe",id,-2,"FlowSlip"..toeVariant,w,h,0,
            fx*min(.92,1.3*sqrt(snow)),.88,.93,1)
    end
    r.poolPose=nil
    basin(self,put,r,c,0,true,fx)
    basin(self,put,r,c,1,false,fx)
    if s.frost>.0005 then
        local density=min(1,s.frost*2.35)
        -- Sparse dendrites cover lateral distance before their branches thicken.
        local reach=sqrt(density)
        local dry=1-.70*min(1,c.feed+c.headIce+c.bank*.60)
        local variant=1+math.floor(A.unit(c.site,681)*2)
        onEdge(self,put,r,.025,"hoar",id,1,"FlowHoar"..variant,8+21*reach,6+14*reach,0,
            fx*dry*min(1,1.27*reach),.87,.96,1)
        -- Frost branches occupy the flank, leaving the hanging tip at the
        -- outlet distinct even when both have accumulated on a short route.
        onEdge(self,put,r,.80,"lipRime",id,1,"FlowHoar"..(3-variant),6+12*reach,3+7*reach,0,
            fx*.71*max(0,reach-.09)*(1-.67*min(1,c.pool+c.glaze)),.83,.93,1)
    end
end

-- Follow the last few units of this parcel's actual path. End each stamp at
-- a join; short circumscribed tangents keep the pigment against curved gilt.
local function sandWash(self,put,r,b,slot,p,height,alpha,pigment)
    local head=p*r.length
    local tail=max(0,head-6-13*pigment)
    local count=0
    for j=#r.parts,1,-1 do
        local part=r.parts[j]
        local a,z=max(tail,part.from),min(head,part.from+part.length)
        if z>a then
            local radius=part.radius
            local n=radius and math.ceil((z-a)/sqrt(4*radius)) or 1
            local length=(z-a)/n
            local width,h,lift=length,height,0
            if radius then
                width=2*radius*math.sin(length/(2*radius))
                if part.normal<0 then
                    lift=radius*(1-math.cos(length/(2*radius)))
                    h=min(h,.72*radius-lift)
                end
            end
            for k=1,n do
                if count==6 then return end
                count=count+1
                local at=(z-(k-.5)*length)/r.length
                local q=onEdge(self,put,r,at,"sandWash",(slot-1)*6+count,0,"SandWash",
                    width,h,lift,alpha,1,.96,.89)
                if q then q.routeID,q.parcelSerial,q.washP=r.id,b.serial,at end
            end
        end
        if part.from<=tail then break end
    end
end
local function parcel(self,put,r,b,slot,progress,fx)
    local p=position(r,progress)
    local token=r.id*2147483648+b.serial
    local variant=1+math.floor(A.unit(b.shape,9)*2)
    local steamW,steamH=3,2
    if b.snow>.007 then
        local m=sqrt(min(.6,b.snow))
        local w,h=4+30*m,2+13*m
        local snowRoute=r.snowRoute or r
        local snowP=p
        if self.geom.portraitRim then
            w,h=w*.58,h*.58
            if r.snowRoute then snowP=progress*(.62+.38*progress) end
        end
        steamW,steamH=w,h
        -- Space crumbs by distance along the route, not around screen Y.
        -- Each takes its own local tangent through a rounded corner.
        if snowP>0 then
            local tail=max(0,snowP-min(.08,10/snowRoute.length))
            local trail=onEdge(self,put,snowRoute,tail,"snowTrail",slot,0,"FlowSlip"..(3-variant),w*.63,h*.61,0,
                fx*m*.95,.83,.92,1)
            if trail then trail.routeID,trail.parcelSerial=r.id,b.serial end
        end
        local quad=onEdge(self,put,snowRoute,snowP,"sliding",slot,1,"FlowSlip"..variant,w,h,0,
            fx*min(1,.19+2.55*m),.91,.96,1)
        if quad then quad.token,quad.routeID,quad.parcelSerial=token,r.id,b.serial end
    end
    local amount=b.water+b.ice
    if amount<.003 then
        if b.steam then vaporAt(self,r,p,"passSteam",slot,b.shape,steamW,steamH,b.steam,fx*.76) end
        return
    end
    local m=sqrt(min(1,amount))
    local flowing=b.water/amount
    local trailLength=7+32*m
    if flowing>.035 then
        local behind=max(0,p-trailLength*.42/r.length)
        local trail=onEdge(self,put,r,behind,"rill",slot,-1,"FlowRill",trailLength,2+7*m,0,
            fx*min(.95,2.7*m)*flowing,.94,.98,1)
        if trail then trail.routeID,trail.parcelSerial=r.id,b.serial end
        local quad=onEdge(self,put,r,p,"runnel",slot,1,"OverBead",3+12*m,2+8*m,0,
            fx*min(1,.24+2.15*m)*flowing,.91,.98,1)
        if quad then quad.token,quad.routeID,quad.parcelSerial=token,r.id,b.serial end
        if b.sediment and b.sediment>.0001 then
            local pigment=min(1,3.4*b.sediment/amount)
            sandWash(self,put,r,b,slot,p,2+5*m,fx*min(1,3.1*m)*pigment*flowing,pigment)
        end
    end
    if flowing<.97 then
        onEdge(self,put,r,p,"pinnedIce",slot,1,"FlowLens"..variant,7+18*m,2+9*m,0,
            fx*min(1,2.65*m)*(1-flowing),.86,.97,1)
    end
    if b.steam then
        local w,h=3+12*m,2+8*m
        if flowing<.5 then w,h=7+18*m,2+9*m end
        if h>steamH then steamW,steamH=w,h end
        vaporAt(self,r,p,"passSteam",slot,b.shape,steamW,steamH,b.steam,fx*.76)
    end
end

-- The atlas base sits at V=.94 and the point at V=.035. Keep the
-- painted base on the measured metal as the point extends straight down.
local function pendantLength(mass)
    return 17.4*(mass/.27)^.42
end
local function iceSize(r,mass,pack,scale)
    local length=pendantLength(mass)
    local short=21.4*r.pendantScale
    local depth=short+(r.pendantDepth-short)*pack
    local height=min(r.pendantDepth*.82,length*r.pendantScale*(1+.83*pack)*scale)
    if scale>1 then height=min(height,depth*.90) end
    return height,min(2*r.pendantRoom,8*r.pendantScale,(1.3+.38*length)*r.pendantScale*scale)
end
local function hangingIce(self,put,r,c,hook,slot,lane,cache,fx,pack,pendant,vapor)
    local scale=hook.pendantScale
    local x,y,nx,ny,room=hook.pendantX,hook.pendantY,hook.pendantNX,hook.pendantNY,hook.pendantRoom
    local sameBody=cache.version==self.presentationVersion and cache.fx==fx and cache.mass==c.icicle
        and cache.pack==pack and cache.seed==c.site and cache.cycle==c.iceCycle and cache.hook==hook
    local unchanged=sameBody and cache.outlet==c.outlet and cache.bead==c.tipWater
    if pendant and sameBody and cache.body and cache.body.shown then cache.body.pass=self.pass end
    if pendant and unchanged then
        if cache.water and cache.water.shown then cache.water.pass=self.pass end
        if cache.tip and cache.tip.shown then cache.tip.pass=self.pass end
    elseif pendant then
        cache.version,cache.fx,cache.mass,cache.outlet,cache.seed,cache.bead=self.presentationVersion,fx,c.icicle,c.outlet,c.site,c.tipWater
        cache.pack,cache.tip,cache.water,cache.cycle,cache.hook=pack,nil,nil,c.iceCycle,hook
        if not sameBody then cache.body=nil end
    end
    if unchanged and not (vapor and c.tipSteam) then return end
    local seed=c.site
    local h,w=iceSize(hook,c.icicle,pack,self.profile.scale)
    local repaint=pendant and not unchanged
    local branch=lane>1 and lane-1 or nil
    if repaint and c.outlet>.0001 and h<3 then
        local size=min(1,sqrt(c.outlet/.082))
        local bw,bh=scale*(2+5.1*size),scale*(1.9+5.3*size)
        local wet=put(self,"lipWater",slot,0,"OverBead",x,y-.45*bh,0,-1,bw,bh,
            fx*min(1,2.1*size),.92,.98,1)
        if wet then wet.routeID,wet.parcelSerial,wet.brushNX,wet.brushNY=r.id,branch,nx,ny end
        cache.water=wet
    end
    local tip=y-.965*h
    local body=cache.body
    if pendant and not sameBody and c.icicle>0 then
        local v=1+math.floor(A.unit(seed,311)*2)
        body=put(self,"icicle",slot,1,"Icicle"..v,x,y-.50*h,0,-1,w,h,
            fx*min(.99,12*sqrt(c.icicle)),.90,.97,1,nil,nil,nil,nil,seed)
        cache.body=body
        if not body then return end
        body.routeID=r.id
    end
    if c.icicle>0 and not body then return end
    if repaint and c.tipWater>0 then
        local size=min(1,sqrt(c.tipWater/.004))
        local bw,bh=scale*(1.6+3.2*size),scale*(1.6+3.5*size)
        if bw<=2*room then
            local bead=put(self,"icicleTip",slot,2,"OverBead",x,tip-.22*bh,0,-1,bw,bh,
                fx*min(1,2.1*size),.92,.98,1)
            if bead then bead.routeID,bead.parcelSerial,bead.pendant,bead.brushNX,bead.brushNY=r.id,branch,body,nx,ny end
            cache.tip=bead
        end
    end
    if vapor and c.tipSteam and h>0 then
        local plume=self:vapor("icicleSteam",slot,seed,x,y,0,-1,w,.905*h,room,r.side,c.tipSteam,fx)
        if plume then plume.routeID,plume.pendant=r.id,body end
    end
end

local function outlet(self,put,r,c,fx,lane)
    if c.drop<=0 or c.dropP>=1 then return end
    local slot=r.id+2*(lane-1)
    local cycle=c.dropCycle or c.iceCycle
    if c.iceDrop then
        local hook=pendantColumn(r,c,cycle,lane)
        if not hook then return end
        local pack=c.dropPack or 0
        local h,w=iceSize(hook,c.drop,pack,self.profile.scale)
        local p=c.dropP
        local short=21.4*hook.pendantScale
        local travel=short+(hook.pendantDepth-short)*pack-h
        local y=hook.pendantY-h*.50-travel*p*p
        local seed=c.site
        local variant=1+math.floor(A.unit(seed,311)*2)
        put(self,"fallingIce",slot,1,"Icicle"..variant,hook.pendantX,y,0,-1,w,h,
            fx*.99*min(1,(1-p)/.30),.90,.97,1,nil,nil,nil,nil,seed)
        return
    end
    if c.tipOrigin then
        local hook=pendantColumn(r,c,cycle,lane)
        if not hook then return end
        local scale=hook.pendantScale
        local x,y,nx,ny=hook.pendantX,hook.pendantY,hook.pendantNX,hook.pendantNY
        local source=.965*iceSize(hook,c.tipOrigin,c.dropPack or 0,self.profile.scale)
        local m=min(1,sqrt(c.drop/.008))
        local w,h=scale*(1.6+2*m),scale*(2.1+2.6*m)
        local p=c.dropP
        local short=21.4*scale
        local depth=short+(hook.pendantDepth-short)*(c.dropPack or 0)
        local travel=max(0,min(11.5*scale,depth-h-source))
        local drop=put(self,"overflow",slot,2,"OverDrop",x,y-source-h*.5-travel*p*(.22+.78*p),0,-1,w,h,
            fx*min(1,1.7*m)*min(1,(1-p)/.2),.92,.98,1)
        if drop then drop.routeID,drop.parcelSerial,drop.brushNX,drop.brushNY=r.id,lane>1 and lane-1 or nil,nx,ny end
        return
    end
    local x,y,nx,ny,visible,room=A.runoffPoint(r,1)
    if not visible then return end
    local p,m=c.dropP,sqrt(c.drop)
    local w,h=2.3+6*m,3.8+9*m
    if c.solidDrop then w,h=4+10*m,2+7*m end
    if room and room<w*.5 then return end
    -- Gravity acts in screen-down direction after the material leaves the
    -- supporting lip, independent of the direction of its last tangent.
    x=x+nx*(2.5+.7*p); y=y+ny*2.5-h*.5-(2.2*p+11*p*p)
    local drop=put(self,"overflow",r.id,1,c.solidDrop and "FlowSlip1" or "OverDrop",x,y,0,-1,w,h,
        fx*min(1,3*m)*min(1,(1-p)/.22),.88,.96,1)
    if drop then drop.brushNX,drop.brushNY=nx,ny end
end

local terrainInputs={"bankSeed","poolSeed","site","bank","footSnow","feed","headIce","pool","glaze","poolSediment",
    "drift","driftSeed","sandToe","slipMass","slipScar"}
local function drawTerrain(self,put,r,c,s,l,fx,reduced,loop)
    local cache=r.terrainSample
    if not cache then cache={}; r.terrainSample=cache end
    local dirty=r.sandBase and r.sandBase.carved or cache.version~=self.presentationVersion or cache.fx~=fx or cache.sun~=l.sun and c.bank>.003
        or cache.frost~=s.frost or cache.furrow~=c.furrow
        or c.glaze>0 and (cache.pack~=self.snowPack or cache.coating~=self.coatingFrame)
    cache.version,cache.fx,cache.sun,cache.frost,cache.furrow=self.presentationVersion,fx,l.sun,s.frost,c.furrow
    cache.pack,cache.coating=self.snowPack,self.coatingFrame
    for i=1,#terrainInputs do
        local value=c[terrainInputs[i]]
        if value~=cache[i] then cache[i]=value; dirty=true end
    end
    if cache.wetL~=c.sandWet[1] or cache.wetR~=c.sandWet[2] or cache.rimL~=c.sandRim[1] or cache.rimR~=c.sandRim[2] then
        cache.wetL,cache.wetR,cache.rimL,cache.rimR=c.sandWet[1],c.sandWet[2],c.sandRim[1],c.sandRim[2]
        dirty=true
    end
    local f=c.furrow
    if f then
        local bins=A.furrowBins
        local offset=#terrainInputs
        for i=1,bins do
            local j=offset+i
            if cache[j]~=f.cuts[i] or cache[j+bins]~=f.piles[i] or cache[j+2*bins]~=f.peaks[i] then
                cache[j],cache[j+bins],cache[j+2*bins]=f.cuts[i],f.piles[i],f.peaks[i]
                dirty=true
            end
        end
    end
    if dirty then
        if r.sandBase then r.sandBase.carved=nil end
        self.drawingTerrain=r
        deposits(self,put,r,c,s,l,fx,reduced,loop)
        self.drawingTerrain=nil
    else
        r.retainedTerrain=self.pass
        if r.sandBase and r.sandBase.pass==cache.pass then r.sandBase.pass=self.pass end
        if r.sandCrestPose and r.sandCrestPose.pass==cache.pass then r.sandCrestPose.pass=self.pass end
    end
    cache.pass=self.pass
end
local function hideRegion(r)
    if r and r.shown then r.t:Hide(); r.shown=false end
end
local function drawHook(self,put,r,c,lane,fx,pack,pendant,vapor)
    local slot=r.id+2*(lane-1)
    local caches=r.icePresentation
    local cache=caches and caches[lane]
    if not pendant and c.iceDrop and c.icicle==0 and cache and cache.body then
        -- A neighbour may already be animating. Retire this specific body
        -- and its meltwater on the first flight frame between material ticks.
        hideRegion(cache.body)
        hideRegion(cache.tip)
        hideRegion(self.pool.icicleSteam and self.pool.icicleSteam[slot])
        caches[lane]=nil
        cache=nil
        pendant=true
    end
    if not (pendant or vapor and c.tipSteam) then return end
    if c.icicle+c.tipWater+c.outlet==0 then
        if cache and pendant then caches[lane]=nil end
        return
    end
    local hook=cache and cache.cycle==c.iceCycle and cache.seed==c.site and cache.hook
        or pendantColumn(r,c,c.iceCycle,lane)
    if not hook then return end
    if not cache then
        if not caches then caches={}; r.icePresentation=caches end
        cache={}
        caches[lane]=cache
    end
    hangingIce(self,put,r,c,hook,slot,lane,cache,fx,pack,pendant,vapor)
end
local function parkedVapor(self,r,cache,b,slot)
    local old=cache.plume
    cache.plume=nil
    if b.steam then
        cache.plume=vaporAt(self,r,cache.position,"passSteam",slot,b.shape,cache.width,cache.height,b.steam,cache.fx*.76)
    end
    if old~=cache.plume then hideRegion(old) end
end
local function parkedPacket(self,put,r,b,slot,fx,reduced,vapor)
    local parked=r.parkedPackets
    if not parked then parked={}; r.parkedPackets=parked end
    local cache=parked[slot]
    if not cache then cache={}; parked[slot]=cache end
    local same=cache.pass and cache.pass==r.lastTransit and cache.version==self.presentationVersion
        and cache.serial==b.serial and cache.shape==b.shape and cache.ice==b.ice and cache.p==b.p
        and cache.fx==fx and cache.reduced==reduced
    if not same then
        cache.version,cache.serial,cache.shape,cache.p=self.presentationVersion,b.serial,b.shape,b.p
        cache.ice,cache.fx,cache.reduced=b.ice,fx,reduced
        local m=sqrt(reduced and b.ice or min(1,b.ice))
        local variant=reduced and 1 or 1+math.floor(A.unit(b.shape,9)*2)
        cache.position,cache.width,cache.height=position(r,b.p),7+18*m,2+9*m
        cache.body=onEdge(self,put,r,cache.position,"pinnedIce",slot,1,"FlowLens"..variant,
            cache.width,cache.height,0,fx*min(1,2.65*m),.86,.97,1)
    elseif cache.body and cache.body.shown then cache.body.pass=self.pass end
    cache.pass=self.pass
    if not reduced and (vapor or not same) then parkedVapor(self,r,cache,b,slot)
    elseif not reduced and cache.plume and cache.plume.shown then cache.plume.pass=self.pass end
end
function A.drawRunoff(self,s,l,fx,reduced,loop,put,plan)
    local corners=s.runoff and s.runoff[self.key]
    if not corners then return end
    for _,route in ipairs(self.routes) do
        local c=corners[route.id]
        if not plan or plan.terrain then drawTerrain(self,put,route,c,s,l,fx,reduced,loop) end
        local vapor=not plan or plan.vapor
        if vapor then
            if c.headSteam then basinVapor(self,route,c,true,fx) end
            if c.footSteam then basinVapor(self,route,c,false,fx) end
        end
        local pendant=not plan or plan.pendant
        drawHook(self,put,route,c,1,fx,s.snowPack or 0,pendant,vapor)
        local branches=c.iceBranches
        local extras=branches and min((self.effectTier or 2)-1,route.iceLanes-1,#branches) or 0
        for i=1,extras do
            drawHook(self,put,route,branches[i],i+1,fx,s.snowPack or 0,pendant,vapor)
        end
        if not plan or plan.transit then
          if not reduced then
            if c.ripples and route.poolPose and route.poolPose.shown then
                drawWaves(self,put,route,c,route.poolPose,route.poolVariant,fx)
            end
            if route.slideVariant and c.slipMass>.001 then
                rollingSand(self,put,route,c,route.slideVariant,route.slideWidth,route.slideHeight,fx)
            end
          end
          for j,b in ipairs(c.packets) do
            -- A frozen remnant stays visible even in reduced-motion mode.
            if not reduced or b.ice>.015 then
                local progress=loop and (b.p+s.flow)%1 or b.p
                local slot=(route.id-1)*10+j
                if reduced or b.water==0 and b.snow==0 and b.ice>=.003 then
                    parkedPacket(self,put,route,b,slot,fx,reduced,vapor)
                else parcel(self,put,route,b,slot,progress,fx) end
            end
          end
          route.lastTransit=self.pass
          if not reduced then
              if c.drop>0 then outlet(self,put,route,c,fx,1) end
              if c.movingIcicles then
                  for i=1,extras do
                      local b=branches[i]
                      if b.drop>0 then outlet(self,put,route,b,fx,i+1) end
                  end
              end
          end
        elseif vapor and not reduced and route.parkedPackets then
            for j,b in ipairs(c.packets) do
                local slot=(route.id-1)*10+j
                local cache=route.parkedPackets[slot]
                if cache and cache.pass==route.lastTransit and cache.serial==b.serial then parkedVapor(self,route,cache,b,slot) end
            end
        end
    end
end
