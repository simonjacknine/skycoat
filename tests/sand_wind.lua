local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
C.command("symbol aus") -- This fixture measures the bare compass from its own centre.
local state=A.newState(1701)
local settings={effekt=3,reduced=false,blitz=false}
local light={}
A.mixLight(light,720,true)
local edges=A.runtime.edges
local families={"sandCurl","sandRibbon","sandHop","sandEddy"}
local limit={sandCurl=3,sandRibbon=3,sandHop=4,sandEddy=1}
local function draw(key)
    edges[key]:draw(state,light,settings,0,false)
end
local function each(edge,family,visit)
    local count=0
    for i,r in pairs(edge.pool[family] or {}) do
        assert(i<=limit[family])
        if r.shown then
            assert(r.t.shown and r.owner==edge.frame and r.t.blend=="BLEND" and r.flight and r.flightSeed)
            assert(edge:clearQuad(r.x,r.y,r.nx,r.ny,r.w,r.h),"wind crossing a HUD exclusion")
            count=count+1
            if visit then visit(i,r) end
        end
    end
    return count
end
local function ring(r)
    local map=edges.minimap
    for _,h in ipairs({-.5,.5}) do
        for _,w in ipairs({-.5,.5}) do
            local x=r.x+r.ny*w*r.w+r.nx*h*r.h
            local y=r.y-r.nx*w*r.w+r.ny*h*r.h+.012*map.geom.height
            local radius=math.sqrt(x*x+y*y)
            local angle=math.atan2(y,x)%(2*math.pi)
            local supported=false
            for _,seg in ipairs(map.geom.segments) do
                if angle>=seg.a and angle<=seg.b and radius>=seg.r-.001 and radius<=seg.r+map.profile.reach+.001 then
                    supported=true
                end
            end
            assert(supported,"the whole wind quad must fit the current free arc and profile rim")
        end
    end
end

local function segmentDistance(x,y,x1,y1,x2,y2)
    local dx,dy=x2-x1,y2-y1
    local u=math.max(0,math.min(1,((x-x1)*dx+(y-y1)*dy)/(dx*dx+dy*dy)))
    return (x-x1-u*dx)^2+(y-y1-u*dy)^2
end
local function rimDistance(x,y,edge)
    local best=math.huge
    for _,seg in ipairs(edge.geom.segments) do
        if seg.r then
            local dx,dy=x-seg.cx,y-seg.cy
            local a=math.atan2(dy,dx)%(2*math.pi)
            if a>=seg.a and a<=seg.b then best=math.min(best,(math.sqrt(dx*dx+dy*dy)-seg.r)^2) end
            for _,endAngle in ipairs({seg.a,seg.b}) do
                best=math.min(best,(dx-seg.r*math.cos(endAngle))^2+(dy-seg.r*math.sin(endAngle))^2)
            end
        else best=math.min(best,segmentDistance(x,y,seg.x1,seg.y1,seg.x2,seg.y2)) end
    end
    for _,route in ipairs(edge.routes) do
        for _,p in ipairs(route.parts) do
            if p.radius then
                local dx,dy=x-p.cx,y-p.cy
                local angle=(p.turn*(math.atan2(dy,dx)-p.angle))%(2*math.pi)
                if angle<=p.length/p.radius then
                    best=math.min(best,(math.sqrt(dx*dx+dy*dy)-p.radius)^2)
                else best=math.min(best,(x-p.x1)^2+(y-p.y1)^2,(x-p.x2)^2+(y-p.y2)^2) end
            else best=math.min(best,segmentDistance(x,y,p.x1,p.y1,p.x2,p.y2)) end
        end
    end
    return math.sqrt(best)
end

state.kind,state.blowSeed,state.windX="sand",793,1
state.blow,state.sandGust=1,1
local seen,curved,previous={},false,{}
local eddyKeys,stationary,rotation={},false,0
for step=0,300 do
    state.sandTravel=step/40
    local eddies=0
    for _,key in ipairs(C.nativeModuleKeys) do
        draw(key)
        local edge=edges[key]
        seen[key]=seen[key] or {}
        for _,family in ipairs(families) do
            local n=each(edge,family,function(i,r)
                if key=="minimap" then ring(r)
                elseif step%3==0 then
                    for _,a in ipairs({-.5,.5}) do
                        for _,b in ipairs({-.5,.5}) do
                            local x=r.x+a*r.w*r.ny+b*r.h*r.nx
                            local y=r.y-a*r.w*r.nx+b*r.h*r.ny
                            assert(rimDistance(x,y,edge)<=edge.profile.reach+.001,"wind escaped the measured rim on "..key)
                        end
                    end
                end
                if family=="sandEddy" then
                    assert(r.x>0,"positive wind must leave this vortex in the lee")
                    eddyKeys[key]=true
                    local old=previous[key]
                    if old and old.flight==r.flight then
                        assert(math.abs(r.x-old.x)+math.abs(r.y-old.y)<.001,
                            "the lee eddy must turn around one stable anchor")
                        local cross=r.ny*old.nx-r.nx*old.ny
                        stationary=stationary or math.abs(cross)>.02
                        rotation=math.max(rotation,old.rotation+math.abs(math.asin(cross)))
                        old.rotation=old.rotation+math.abs(math.asin(cross))
                    else old={rotation=0} end
                    old.flight,old.x,old.y,old.nx,old.ny=r.flight,r.x,r.y,r.nx,r.ny
                    previous[key]=old
                elseif family=="sandCurl" and key=="minimap" then
                    local old=previous["map"..i]
                    if old and old.flight==r.flight and math.abs(old.nx-r.brushNX)>.002 then curved=true end
                    previous["map"..i]={flight=r.flight,nx=r.brushNX}
                end
            end)
            seen[key][family]=(seen[key][family] or 0)+n
            if family=="sandEddy" then eddies=eddies+n end
        end
    end
    assert(eddies<=2,"only individual frames should carry a corner vortex at the same time")
end
for _,key in ipairs(C.nativeModuleKeys) do
    for _,family in ipairs({"sandCurl","sandRibbon","sandHop"}) do
        assert(seen[key][family]>0,"missing "..family.." on "..key)
    end
end
assert(curved and stationary and rotation>math.pi and eddyKeys.minimap and eddyKeys.actionbar,
    "a travelling map curl and a turning lee-side vortex must have different paths")

local function sample(amount,rate,wind)
    state.blow,state.sandGust,state.windX=amount,amount,wind
    local ticks,total,speed,steps,life=0,0,0,0,0
    local old,first={},{}
    local hops,hasRebound={},false
    for tick=0,500 do
        state.sandTravel=tick*.08*rate
        draw("actionbar")
        local edge=edges.actionbar
        local n=each(edge,"sandCurl",function(i,r)
            local o=old[i]
            if o and o.tick==tick-1 and o.flight==r.flight then
                local dx=(r.x-o.x)*wind
                assert(dx>=-.01,"the travelling curl must advance downwind on a straight rail")
                speed,steps=speed+dx,steps+1
                life=math.max(life,(tick-first[i])*.08)
            else first[i]=tick end
            old[i]={tick=tick,flight=r.flight,x=r.x}
        end)
        local grains=each(edge,"sandHop",function(i,r)
            if r.brushNY>.999 then
                local bottom=r.y-edge.geom.rim.top-(math.abs(r.nx)*r.w+math.abs(r.ny)*r.h)*.5
                assert(bottom>=-.001 and bottom+r.h<22)
                local h=hops[i]
                if not h or h.flight~=r.flight then h={flight=r.flight,peaks=0}; hops[i]=h end
                if h.last and h.rising and h.last>bottom+.05 then h.peaks=h.peaks+1 end
                if h.last then h.rising=bottom>h.last+.05 end
                if h.peaks>=2 and bottom<1 then hasRebound=true end
                h.last=bottom
            end
        end)
        total=total+n+grains; ticks=ticks+1
    end
    assert(steps>0)
    return total/ticks,speed/(steps*.08),life,hasRebound
end
local nl,vl,tl=sample(.32,.11,1)
local nm,vm,tm=sample(.62,.20,1)
local nh,vh,th,hops=sample(1,.32,1)
assert(nl<nm and nm<nh and vl<vm and vm<vh and tl<tm and tm<th and hops,
    "stronger storms need denser, faster, longer visible trails and rebounding grains")
sample(1,.32,-1)

-- A very long storm wraps the persisted travel clock. This is the same
-- placement and particle token on either side of a complete clock period.
for _,phase in ipairs({.125,.25,.5,.75,.875}) do
    state.sandTravel=phase
    draw("actionbar")
    local poses={}
    for _,family in ipairs(families) do
        poses[family]={}
        each(edges.actionbar,family,function(i,v)
            poses[family][i]={v.x,v.y,v.nx,v.ny,v.flight,v.flightSeed}
        end)
    end
    state.sandTravel=4096+phase
    draw("actionbar")
    for _,family in ipairs(families) do
        each(edges.actionbar,family,function(i,v)
            local o=assert(poses[family][i],"clock wrap changed visible slots")
            assert(math.abs(v.x-o[1])+math.abs(v.y-o[2])+math.abs(v.nx-o[3])+math.abs(v.ny-o[4])<.000001
                and o[5]==v.flight and o[6]==v.flightSeed,"clock wrap changed the flight geometry or brush token")
            poses[family][i]=nil
        end)
        assert(not next(poses[family]),"clock wrap lost a visible flight")
    end
end

-- The same wind event resizes with the profile and retains its brightness.
settings.effekt=3
local r
for i=0,80 do
    state.sandTravel=i/40; draw("actionbar")
    each(edges.actionbar,"sandCurl",function(_,v) if v.alpha>.35 then r=v end end)
    if r then break end
end
assert(r)
local width,shape,full=r.w,r.asset,r.alpha
settings.effekt=1; draw("actionbar")
assert(r.shown and r.w<width and r.asset==shape and r.alpha==full)
local strong=state.sandTravel
settings.reduced=true; draw("actionbar")
local still={}
each(edges.actionbar,"sandHop",function(i,v) still[i]={v.x,v.y,v.nx,v.ny} end)
for i=1,5 do
    state.sandTravel=strong+i; draw("actionbar")
    for _,family in ipairs({"sandCurl","sandRibbon","sandEddy"}) do assert(each(edges.actionbar,family)==0) end
    each(edges.actionbar,"sandHop",function(i,v)
        local o=assert(still[i]); assert(v.x==o[1] and v.y==o[2] and v.nx==o[3] and v.ny==o[4])
    end)
end
settings.reduced=false; settings.effekt=3
state.kind,state.age,state.groundSand="clear",8,1
draw("actionbar")
for _,family in ipairs(families) do assert(each(edges.actionbar,family)==0,"clear desert produced new airborne sand") end
-- Once a particle has retired, a few tenths of a second of residual pressure
-- cannot launch a fresh flight in the following weather episode.
state.age=.2
for i=0,64 do
    state.sandTravel=i/16; draw("actionbar")
    for _,family in ipairs(families) do assert(each(edges.actionbar,family)==0,"new flight after the storm") end
end
state.kind,state.windX="sand",1

bar.layout{horizontal=false,count=6,rows=1,scale=.8}
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
local vertical=false
for i=0,150 do
    state.sandTravel=i/25; draw("actionbar")
    each(edges.actionbar,"sandCurl",function(_,v) if math.abs(v.brushNX)>.99 then vertical=true end end)
end
assert(vertical,"a tall Edit Mode bar needs a gust along its vertical rail")
TargetFrame.visible=false; C.event("PLAYER_TARGET_CHANGED"); draw("target")
assert(not edges.target.frame:IsVisible())
local map=edges.minimap
local blockers={}
local ax,ay=map.geom.anchor:GetCenter()
for i,seg in ipairs(map.geom.segments) do
    if i~=1 then
        local a=(seg.a+seg.b)*.5
        blockers[#blockers+1]=C.native(Minimap,"Texture",ax+seg.cx+seg.r*math.cos(a),ay+seg.cy+seg.r*math.sin(a),6,6)
    end
end
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
assert(#map.geom.segments==1 and #map.routes==0,"fixture must leave a single unconnected map sector")
local inSector=0
for i=0,120 do
    state.sandTravel=i/35; draw("minimap")
    inSector=inSector+each(map,"sandCurl",function(_,v) ring(v) end)
end
assert(inSector>5,"the remaining free sector must still carry a travelling curl")
for _,obj in ipairs(blockers) do obj.visible=false end
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
MinimapCompassTextureUnderlay.visible=true
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
local g=edges.minimap.geom
for i=0,120 do
    state.sandTravel=i/30; C.facing=i*.06; draw("minimap")
    for _,family in ipairs(families) do each(edges.minimap,family,function(_,v) ring(v) end) end
end
assert(g.rotating)
print("Geometrische Böen, ortsfeste Leewirbel und springende Sandkörner an fünf geschützten Rahmen geprüft.")
