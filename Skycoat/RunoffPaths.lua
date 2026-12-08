local _, A = ...
local abs, min, max = math.abs, math.min, math.max
local sin, cos, acos, asin = math.sin, math.cos, math.acos, math.asin
local pi, quarter = math.pi, math.pi*.5
local huge, sqrt = math.huge, math.sqrt

local function route(key,side,round)
    return {key=key,id=side==-1 and 1 or 2,side=side,round=round,length=0,parts={},covered={}}
end
local function append(r,p,length)
    p.from,p.length=r.length,length
    r.length=r.length+length
    r.parts[#r.parts+1]=p
end
local function line(r,x1,y1,x2,y2)
    local dx,dy=x2-x1,y2-y1
    local squared=dx*dx+dy*dy
    if squared<.00001*.00001 then return end
    local length=sqrt(squared)
    local invLen=1/length
    local tx,ty=dx*invLen,dy*invLen
    append(r,{x1=x1,y1=y1,x2=x2,y2=y2,dx=dx,dy=dy,invLen=invLen,
        tx=tx,ty=ty,nx=-r.side*ty,ny=r.side*tx},length)
end
local function arcPart(r,cx,cy,radius,a,b,turn)
    local ca,sa,cb,sb=cos(a),sin(a),cos(b),sin(b)
    local normal=-r.side*turn
    local length=abs(b-a)*radius
    local p={cx=cx,cy=cy,radius=radius,angle=a,turn=turn,normal=normal,angleRate=turn/radius,
        invLen=length>0 and 1/length or 0,x1=cx+radius*ca,y1=cy+radius*sa,x2=cx+radius*cb,y2=cy+radius*sb}
    if not r.parts[1] then p.startNX,p.startNY=normal*ca,normal*sa end
    r.endNX,r.endNY=normal*cb,normal*sb
    append(r,p,length)
end
local function arc(r,cx,cy,radius,a,b)
    -- Split at the extrema so each coordinate is monotone for exact clipping.
    -- The pieces still sample the original circle, including the invisible gaps.
    local turn=b>a and 1 or -1
    local q=turn==1 and math.floor(a/quarter+.0000001)+1 or math.ceil(a/quarter-.0000001)-1
    local cut=q*quarter
    while (b-cut)*turn>.0000001 do
        arcPart(r,cx,cy,radius,a,cut,turn)
        a,cut=cut,cut+turn*quarter
    end
    arcPart(r,cx,cy,radius,a,b,turn)
end

-- Each interior point carries the radius of the turn at that corner. Both
-- lines meet the circle tangentially. The 45-degree face on the action bar is
-- retained between two short turns, even on a narrow vertical layout.
local function newWorkspace()
    return {points={{},{},{},{},{},{}},starts={},ends={}}
end
local workspaces={newWorkspace()}
local depth=0
local function corner(i,x,y,radius)
    local p=workspaces[depth].points[i]
    p[1],p[2],p[3]=x,y,radius
end
local function outline(r,count)
    local points=workspaces[depth].points
    local x,y=points[1][1],points[1][2]
    local ux,uy=points[2][1]-x,points[2][2]-y
    local before=sqrt(ux*ux+uy*uy)
    ux,uy=ux/before,uy/before
    for i=2,count-1 do
        local p,nxt=points[i],points[i+1]
        local vx,vy=nxt[1]-p[1],nxt[2]-p[2]
        local after=sqrt(vx*vx+vy*vy)
        vx,vy=vx/after,vy/after
        local cross,dot=ux*vy-uy*vx,ux*vx+uy*vy
        local turn=cross>0 and 1 or -1
        local slope=abs(cross)/(1+dot)
        local trim=min(p[3]*slope,before*.45,after*.45)
        local radius=trim/slope
        local tx,ty=p[1]-ux*trim,p[2]-uy*trim
        line(r,x,y,tx,ty)
        local cx,cy=tx-turn*uy*radius,ty+turn*ux*radius
        local a=math.atan2(ty-cy,tx-cx)
        arc(r,cx,cy,radius,a,a+math.atan2(cross,dot))
        x,y=p[1]+vx*trim,p[2]+vy*trim
        ux,uy,before=vx,vy,after
    end
    local last=points[count]
    line(r,x,y,last[1],last[2])
    return r
end

local function farther(s,old,side)
    return not old or side*s.cx>side*old.cx+.025
        or abs(s.cx-old.cx)<=.025 and side*s.cy<side*old.cy
end
local function map(g,key,side)
    local upper,lower
    for _,s in ipairs(g.segments) do
        if s.r and s.r>0 and s.b>s.a and cos((s.a+s.b)*.5)*side>0 then
            -- On a bar of independent compasses, use the outermost painted
            -- rim on each side. Spread the outlets over a vertical bar too.
            if s.face=="top" and farther(s,upper,side) then upper=s
            elseif s.face=="bottom" and farther(s,lower,side) then lower=s end
        end
    end
    if not upper or not lower or abs(upper.r-lower.r)>.025 or abs(upper.cx-lower.cx)>.025
        or abs(upper.cy-lower.cy)>.025 then return end
    local left=side==-1
    local lo=lower.a-(left and 0 or 2*pi)
    local hi=lower.b-(left and 0 or 2*pi)
    local a=upper.a+(upper.b-upper.a)*(left and .26 or .77)
    local b=lo+(hi-lo)*(left and .84 or .50)
    local r=route(key,side,true)
    arc(r,upper.cx,upper.cy,upper.r,a,b)
    -- Distances may extend beyond the source or outlet. A deposit there can
    -- still occupy the neighbouring supported metal. The right outlet has
    -- particularly little room between the lower compass tip and zoom buttons.
    local upperEnd,lowerStart=upper.b,lo
    if left and not g.uiShape and not g.rotating and g.anchorAtlas=="ui-hud-minimap-frame" and abs(g.width-g.height)>1
        and abs(upper.b-math.rad(161))<.001 and abs(lo-math.rad(201))<.001 then
        -- On the fixed 430 x 452 atlas the west gilded tip protrudes from
        -- about 174 to 186 degrees. The outer metal remains continuous to
        -- either side. Reserve extra room for antialiasing and the full quad.
        upperEnd,lowerStart=math.rad(170.5),math.rad(189.5)
    end
    local k=-side*upper.r
    local u,v=(upper.a-a)*k,(upperEnd-a)*k
    local l,h=(lowerStart-a)*k,(hi-a)*k
    r.sectors={{min(u,v),max(u,v)},{min(l,h),max(l,h)}}
    return r
end

local function header(g,key,side)
    -- In QuestTracker.PNG the 300 x 30 secondary header has gold at rows 3
    -- and 24. The 300 x 40 primary has gold at rows 6 and 33. At the ends
    -- the painted backing feathers from roughly |x|=125 to 130. Trace that
    -- narrow shoulder between the two rails at either end of the header.
    local primary=g.anchorAtlas=="ui-questtracker-primary-objective-header" or g.anchorAtlas=="ui-questtracker-primary-objective-header-c60"
    local top=g.height*(primary and .33 or .40)
    local bottom=-g.height*(primary and .35 or .34)
    local edge=min(130,g.width*.47)
    corner(1,side*(edge-32),top)
    corner(2,side*(edge-5),top,2)
    corner(3,side*(edge-3),top-4,2)
    corner(4,side*edge,bottom+2,1.3)
    corner(5,side*(edge-.5),bottom,1.3)
    corner(6,side*(edge-12),bottom)
    return outline(route(key,side,false),6)
end

local function portrait(g,key,side)
    local player=key=="player"
    local container=player and g.owner.PlayerFrameContainer or g.owner.TargetFrameContainer
    local face=player and container.PlayerPortrait or container.Portrait
    local box=A.edgeBox(face,g.anchor)
    if not box then return end
    local w,h=box.right-box.left,box.top-box.bottom
    local cx,cy=(box.left+box.right)*.5,(box.top+box.bottom)*.5
    -- Mainline/PlayerFrame.xml and TargetFrame.xml place 60 and 58 unit
    -- portraits at (-62,1) and (61,2). A moved portrait no longer matches
    -- the gilt ring painted on FrameTexture. Its plate can still be used.
    local size=player and 60 or 58
    if abs(w-size)>1 or abs(h-size)>1 or abs(cx-(player and -62 or 61))>1
        or abs(cy-(player and 1 or 2))>1 then return end
    local radius=(w+h)*.25+2
    local r=route(key,side,true)
    arc(r,cx,cy,radius,math.rad(player and 100 or 85),player and 3*quarter or -quarter)
    -- The player atlas flattens below the portrait before turning up into
    -- the square corner embellishment. The target's medallion stays round.
    if player then line(r,cx,cy-radius,cx+12,cy-radius) end
    return r
end
local function unit(g,key,side)
    if (key=="player" and side==-1) or (key=="target" and side==1) then return portrait(g,key,side) end
    local plateTop,plateBottom,x
    for _,s in ipairs(g.segments) do
        if s.face=="side" and s.nx==side then x=s.x1
        elseif s.x2 and s.x2-s.x1>60 then
            if s.face=="top" then plateTop=s.y1 elseif s.face=="bottom" then plateBottom=s.y1 end
        end
    end
    if not (x and plateTop and plateBottom) then return end
    -- The plate backing rounds outward above the bars and back under the
    -- mana bezel. On the target, its painted top is just below the margin
    -- reserved by UnitEdges for the overhanging faction backing.
    if key=="target" then plateTop=plateTop-1.5 end
    corner(1,x-side*32,plateTop)
    corner(2,x,plateTop,5.5)
    corner(3,x,plateBottom,5)
    corner(4,x-side*20,plateBottom)
    local plate=outline(route(key,side,false),4)
    if g.portraitRim then
        -- Powder on the inner shoulder stops where the raised nameplate
        -- meets the portrait. The plate itself still carries liquid around
        -- its outer end and under the power bar.
        local snow=route(key,side,true)
        local join=asin((plateTop-1)/32)
        arc(snow,-62,1,32,math.rad(70),join)
        line(snow,-62+32*cos(join),plateTop,-34,plateTop)
        plate.snowRoute=snow
    end
    return plate
end
local function capBounds(g,side)
    local caps=g.owner and g.owner.EndCaps
    local cap=caps and caps[side==-1 and "LeftEndCap" or "RightEndCap"]
    local art=cap and cap.Texture
    local atlas=side==-1 and "ui-hud-actionbar-gryphon-left" or "ui-hud-actionbar-gryphon-right"
    if art and art:GetParent()==cap and A.edgeVisible(art) and A.edgeAtlas(art)==atlas then
        return A.edgeBox(cap,g.anchor,.75),A.edgeBox(art,g.anchor,.75)
    end
end
local function touchesShelf(box,left,right,bottom,top)
    return box and box.left<right and box.right>left and box.bottom<top and box.top>bottom
end
local function shelf(g,side,x,y,ny,inset,limit,cap,art)
    local hw,hh=16,5
    local bottom,top=min(y,y+2*ny*hh),max(y,y+2*ny*hh)
    local inside=x-side*(inset+hw)
    local left,right=min(x,inside),max(x,inside)
    if not touchesShelf(cap,left,right,bottom,top) and not touchesShelf(art,left,right,bottom,top) then
        return inset
    end
    -- A stock gryphon can cover the corner while the upper and lower rails
    -- continue under it. Walk inward on the same rail to the first place with
    -- room for a resting deposit. Stay within this corner's half of the bar.
    local d=inset
    while d<=limit do
        local site=x-side*d
        if A.edgeClear(g,site,y+ny*hh,0,ny,hw,hh) then
            local room=huge
            for _,b in ipairs(g.blocks) do
                if b.bottom<top and b.top>bottom then room=min(room,max(b.left-site,site-b.right)) end
            end
            return d,room
        end
        if d==limit then break end
        d=min(limit,d+2)
    end
    return inset,0
end
local function action(g,key,side)
    local rim=g.rim
    if not rim then return end
    local w,h=rim.right-rim.left,rim.top-rim.bottom
    if w<=12 or h<=12 then return end
    local x=side==-1 and rim.left or rim.right
    local t,b=rim.top,rim.bottom
    local cap,art=capBounds(g,side)
    local upper,headRoom=shelf(g,side,x,t,1,min(38,w*.35),w*.5-16,cap,art)
    local lower,footRoom=shelf(g,side,x,b,-1,min(20,w*.28),w*.5-16,cap,art)
    local r=route(key,side,false)
    r.headRoom,r.footRoom=headRoom,footRoom
    -- MainActionBar's nine-slice turns six units inboard of the outer lip.
    -- Its endcaps and pager have independently movable rectangles in g.blocks.
    corner(1,x-side*upper,t)
    corner(2,x-side*6,t,1.8)
    corner(3,x,t-6,1.8)
    corner(4,x,b+6,1.8)
    corner(5,x-side*6,b,1.8)
    corner(6,x-side*lower,b)
    return outline(r,6)
end

local function rectangle(g,key,side)
    local rim=g.rim
    local x=side==-1 and rim.left or rim.right
    local width=rim.right-rim.left
    local r=route(key,side,false)
    -- A square border has a real right-angle turn. Keep the stream on the
    -- outside of that corner throughout its descent to the receiving lip.
    line(r,x-side*min(38,width*.25),rim.top,x,rim.top)
    line(r,x,rim.top,x,rim.bottom)
    line(r,x,rim.bottom,x-side*min(20,width*.25),rim.bottom)
    return r
end

-- Restrict one monotone component to a rectangle's slab. Segment distances
-- at entry and exit are analytic for both lines and circles. This runs only
-- when the adapter binds a changed layout.
local function axisRange(p,first,center,low,high,vmin,vmax,inverse,scale)
    if vmin>=low and vmax<=high then return 0,p.length end
    local a,b=max(vmin,low),min(vmax,high)
    if p.radius then
        local r=p.radius
        local start=inverse(max(-1,min(1,(first-center)/r)))
        a=r*abs(inverse(max(-1,min(1,(a-center)/r)))-start)
        b=r*abs(inverse(max(-1,min(1,(b-center)/r)))-start)
    else
        a,b=(a-first)*scale,(b-first)*scale
    end
    return min(a,b),max(a,b)
end
local function clip(r,blocks,work)
    if not blocks[1] then return true end
    local starts,ends=work.starts,work.ends
    local last
    for _,p in ipairs(r.parts) do
        local xmin,xmax=min(p.x1,p.x2),max(p.x1,p.x2)
        local ymin,ymax=min(p.y1,p.y2),max(p.y1,p.y2)
        local xScale=p.dx and p.dx~=0 and p.length/p.dx
        local yScale=p.dy and p.dy~=0 and p.length/p.dy
        local count=0
        for _,b in ipairs(blocks) do
            if xmax>b.left and xmin<b.right and ymax>b.bottom and ymin<b.top then
                local x0,x1=axisRange(p,p.x1,p.cx,b.left,b.right,xmin,xmax,acos,xScale)
                local y0,y1=axisRange(p,p.y1,p.cy,b.bottom,b.top,ymin,ymax,asin,yScale)
                local enter,leave=max(x0,y0),min(x1,y1)
                if leave>enter then
                    count=count+1
                    starts[count],ends[count]=p.from+enter,p.from+leave
                end
            end
        end
        if count>0 then
            -- A gap follows the ith sorted end if the next sorted start is
            -- beyond it. Scratch spans one part; each route owns its merged cuts.
            for i=count+1,#starts do starts[i],ends[i]=nil,nil end
            if count>1 then table.sort(starts); table.sort(ends) end
            local enter=starts[1]
            for i=1,count do
                local leave=ends[i]
                if i==count or starts[i+1]>leave+.00001 then
                    if last and enter<=last[2]+.00001 then
                        last[2]=max(last[2],leave)
                    else
                        last={enter,leave}
                        r.covered[#r.covered+1]=last
                    end
                    enter=starts[i+1]
                end
            end
        end
    end
    return not (last and last[1]<=.00001 and last[2]>=r.length-.00001)
end

-- A three-piece capsule has two circular caps joined by straight rails.
-- Gravity runs down an end cap on a horizontal bar and down a side rail on
-- a vertical one. All distances are measured in the decoration's coordinates.
local function capsule(g,key,side)
    local radius=g.capsule.radius
    local half=g.capsule.span*.5
    local r=route(key,side,g.capsule.vertical)
    if g.capsule.vertical then
        local wall=side==1 and 0 or pi
        local sweep=side*math.rad(62)
        arc(r,0,half,radius,wall+sweep,wall)
        line(r,side*radius,half,side*radius,-half)
        arc(r,0,-half,radius,wall,wall-sweep)
    else
        local shoulder=side*(half-min(26,half*.55))
        line(r,shoulder,radius,side*half,radius)
        arc(r,side*half,0,radius,quarter,quarter-side*pi)
        line(r,side*half,-radius,shoulder,-radius)
    end
    return r
end

local layouts={
    minimap={build=map,["ui-hud-minimap-frame"]=true,["ui-hud-minimap-frame-circle"]=true,
        ["ui-hud-minimap-frame-c60"]=true,["ui-hud-minimap-frame-circle-c60"]=true},
    tracker={build=header,["ui-questtracker-primary-objective-header"]=true,["ui-questtracker-primary-objective-header-c60"]=true,["ui-questtracker-secondary-objective-header"]=true},
    player={build=unit,["ui-hud-unitframe-player-portraiton"]=true},
    target={build=unit,["ui-hud-unitframe-target-portraiton"]=true,["ui-hud-unitframe-target-portraiton-c60"]=true,["ui-hud-unitframe-target-rare-portraiton"]=true},
    actionbar={build=action,["ui-hud-actionbar-frame"]=true,["ui-hud-actionbar-frame-2x"]=true,
        ["ui-hud-actionbar-frame-c60"]=true,["ui-hud-actionbar-frame-c60-2x"]=true},
}
local outerLayouts={rect=rectangle,round=map}
local function buildSide(build,g,key,side,work)
    local r=build(g,key,side)
    if r and r.snowRoute then clip(r.snowRoute,g.blocks,work) end
    if r and A.finite(r.length) and r.length>1 and clip(r,g.blocks,work) then return r end
end
function A.runoffPaths(key,g)
    local out={}
    if not g or g.standby or g.unsafe or type(g.blocks)~="table"
        or type(g.segments)~="table" or not A.finite(g.width) or g.width<=0
        or not A.finite(g.height) or g.height<=0 then return out end
    local layout=layouts[key]
    local build
    if g.disks and not g.portraitRim then build=map
    elseif g.capsule then build=capsule
    elseif g.uiShape then build=outerLayouts[g.uiShape]
    elseif layout and layout[g.anchorAtlas] then build=layout.build end
    if not build then return out end
    depth=depth+1
    local work=workspaces[depth]
    if not work then work=newWorkspace(); workspaces[depth]=work end
    for side=-1,1,2 do
        local ok,r=pcall(buildSide,build,g,key,side,work)
        if ok and r then out[#out+1]=r end
    end
    depth=depth-1
    return out
end

-- Anchor-local contact, outward unit normal, enabled contact and available
-- tangent half-width beside a compass gap or sculpture. The renderer checks the full
-- offset sprite quad (including a falling drop) against the current HUD.
function A.runoffPoint(r,p)
    if not r or not r.parts or not A.finite(p) then return end
    local parts,sectors,covered=r.parts,r.sectors,r.covered
    local at=max(0,min(1,p))*r.length
    local room=huge
    if sectors then
        room=0
        for i=1,#sectors do
            local s=sectors[i]
            if not s then break end
            if at>s[1] and at<s[2] then room=min(at-s[1],s[2]-at); break end
        end
    end
    if p<=0 and r.headRoom then room=min(room,r.headRoom) end
    if p>=1 and r.footRoom then room=min(room,r.footRoom) end
    for i=1,#covered do
        local s=covered[i]
        if not s or at<s[1] then break end
        if at<=s[2] then room=0; break end
    end
    if p<=0 then
        local first=parts[1]
        if first and first.invLen and (first.nx or first.startNX) then
            return first.x1,first.y1,first.startNX or first.nx,first.startNY or first.ny,room>0,room
        end
    elseif p>=1 then
        local last=parts[#parts]
        if last and last.invLen and last.length>0 and (last.nx or r.endNX) then
            return last.x2,last.y2,last.nx or r.endNX,last.ny or r.endNY,room>0,room
        end
    end
    for i=1,#parts do
        local part=parts[i]
        if not part then return end
        local d=at-part.from
        if d<=part.length or i==#parts then
            if part.radius then
                local a=part.angle+(part.angleRate and d*part.angleRate or part.turn*d/part.radius)
                local ux,uy=cos(a),sin(a)
                return part.cx+part.radius*ux,part.cy+part.radius*uy,
                    ux*part.normal,uy*part.normal,room>0,room
            end
            return part.x1+part.tx*d,part.y1+part.ty*d,part.nx,part.ny,room>0,room
        end
    end
end
