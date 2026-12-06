local _, A = ...
local abs, min, max = math.abs, math.min, math.max
local sin, cos, acos, asin = math.sin, math.cos, math.acos, math.asin
local pi, quarter = math.pi, math.pi*.5
local huge = math.huge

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
    local length=math.sqrt(dx*dx+dy*dy)
    if length<.00001 then return end
    local tx,ty=dx/length,dy/length
    append(r,{x1=x1,y1=y1,x2=x2,y2=y2,tx=tx,ty=ty,nx=-r.side*ty,ny=r.side*tx},length)
end
local function arcPart(r,cx,cy,radius,a,b,turn)
    append(r,{cx=cx,cy=cy,radius=radius,angle=a,turn=turn,normal=-r.side*turn,
        x1=cx+radius*cos(a),y1=cy+radius*sin(a),x2=cx+radius*cos(b),y2=cy+radius*sin(b)},
        abs(b-a)*radius)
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
local function outline(r,points)
    local x,y=points[1][1],points[1][2]
    for i=2,#points-1 do
        local prev,p,nxt=points[i-1],points[i],points[i+1]
        local ux,uy=p[1]-prev[1],p[2]-prev[2]
        local vx,vy=nxt[1]-p[1],nxt[2]-p[2]
        local before,after=math.sqrt(ux*ux+uy*uy),math.sqrt(vx*vx+vy*vy)
        ux,uy,vx,vy=ux/before,uy/before,vx/after,vy/after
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
    end
    local last=points[#points]
    line(r,x,y,last[1],last[2])
    return r
end

local function map(g,key,side)
    local upper,lower
    for _,s in ipairs(g.segments) do
        if s.r and s.r>0 and s.b>s.a and cos((s.a+s.b)*.5)*side>0 then
            -- On a bar of independent compasses, use the outermost painted
            -- rim on each side. Spread the outlets over a vertical bar too.
            local function farther(old)
                return not old or side*s.cx>side*old.cx+.025
                    or abs(s.cx-old.cx)<=.025 and side*s.cy<side*old.cy
            end
            if s.face=="top" and farther(upper) then upper=s
            elseif s.face=="bottom" and farther(lower) then lower=s end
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
    return outline(route(key,side,false),{
        {side*(edge-32),top},{side*(edge-5),top,2},
        {side*(edge-3),top-4,2},{side*edge,bottom+2,1.3},
        {side*(edge-.5),bottom,1.3},{side*(edge-12),bottom},
    })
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
    local plate=outline(route(key,side,false),{
        {x-side*32,plateTop},{x,plateTop,5.5},{x,plateBottom,5},{x-side*20,plateBottom},
    })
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
    return outline(r,{
        {x-side*upper,t},{x-side*6,t,1.8},{x,t-6,1.8},
        {x,b+6,1.8},{x-side*6,b,1.8},{x-side*lower,b},
    })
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
local function axisRange(p,first,last,center,low,high,inverse)
    local vmin,vmax=min(first,last),max(first,last)
    if vmax<=low or vmin>=high then return end
    if vmin>=low and vmax<=high then return 0,p.length end
    local a,b=max(vmin,low),min(vmax,high)
    if p.radius then
        local r=p.radius
        local start=inverse(max(-1,min(1,(first-center)/r)))
        a=r*abs(inverse(max(-1,min(1,(a-center)/r)))-start)
        b=r*abs(inverse(max(-1,min(1,(b-center)/r)))-start)
    else
        local k=p.length/(last-first)
        a,b=(a-first)*k,(b-first)*k
    end
    return min(a,b),max(a,b)
end
local function clip(r,blocks)
    local cuts={}
    for _,p in ipairs(r.parts) do
        for _,b in ipairs(blocks) do
            local x0,x1=axisRange(p,p.x1,p.x2,p.cx,b.left,b.right,acos)
            if x0 then
                local y0,y1=axisRange(p,p.y1,p.y2,p.cy,b.bottom,b.top,asin)
                if y0 then
                    local enter,leave=max(x0,y0),min(x1,y1)
                    if leave>enter then cuts[#cuts+1]={enter+p.from,leave+p.from} end
                end
            end
        end
    end
    table.sort(cuts,function(a,b) return a[1]<b[1] end)
    local last
    for _,s in ipairs(cuts) do
        if last and s[1]<=last[2]+.00001 then
            last[2]=max(last[2],s[2])
        else
            r.covered[#r.covered+1]=s
            last=s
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
local function buildSide(build,g,key,side)
    local r=build(g,key,side)
    if r and r.snowRoute then clip(r.snowRoute,g.blocks) end
    if r and A.finite(r.length) and r.length>1 and clip(r,g.blocks) then return r end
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
    for side=-1,1,2 do
        local ok,r=pcall(buildSide,build,g,key,side)
        if ok and r then out[#out+1]=r end
    end
    return out
end

-- Anchor-local contact, outward unit normal, enabled contact and available
-- tangent half-width beside a compass gap or sculpture. The renderer checks the full
-- offset sprite quad (including a falling drop) against the current HUD.
function A.runoffPoint(r,p)
    if not r or not r.parts or not A.finite(p) then return end
    local at=max(0,min(1,p))*r.length
    local room=huge
    if r.sectors then
        room=0
        for _,s in ipairs(r.sectors) do
            if at>s[1] and at<s[2] then room=min(at-s[1],s[2]-at); break end
        end
    end
    if p<=0 and r.headRoom then room=min(room,r.headRoom) end
    if p>=1 and r.footRoom then room=min(room,r.footRoom) end
    for _,s in ipairs(r.covered) do
        if at<s[1] then break end
        if at<=s[2] then room=0; break end
    end
    for i,part in ipairs(r.parts) do
        local d=at-part.from
        if d<=part.length or i==#r.parts then
            if part.radius then
                local a=part.angle+part.turn*d/part.radius
                local ux,uy=cos(a),sin(a)
                return part.cx+part.radius*ux,part.cy+part.radius*uy,
                    ux*part.normal,uy*part.normal,room>0,room
            end
            return part.x1+part.tx*d,part.y1+part.ty*d,part.nx,part.ny,room>0,room
        end
    end
end
