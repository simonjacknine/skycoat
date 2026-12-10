local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=dofile("tests/historical/contour_fixture.lua")(C)
local light,settings={},{effekt=3,reduced=true,blitz=false}
A.mixLight(light,720,true)
local function near(a,b,epsilon) return math.abs(a-b)<(epsilon or .000001) end
local function total(list) local n=0; for _,v in ipairs(list) do n=n+v end; return n end
local function drawn(e,name)
    local rows={}
    for _,q in pairs(e.pool[name] or {}) do
        if q.shown and q.pass==e.pass then rows[#rows+1]=q end
    end
    return rows
end
local edges=bar.contours(A)
local function pose(key,id,reference)
    local s=A.newState(1701)
    A.advance(s,720,"clear",nil,1,0,true)
    A.restoreRunoff(s,nil)
    local c=s.runoff[key][id]
    c.drift,s.drift=.86,.86
    s.runoff[key][3-id].drift=.08
    local e=reference or edges[key]
    e:draw(s,light,settings,0,false)
    local base=e.pool.sandDrift[id]
    assert(base and base.shown,"missing real dune on "..key)
    return s,c,e,base
end
local function point(base,u,h)
    local d=(u-.5)*base.w
    return base.x+base.ny*d+base.nx*(h-base.h*.5),base.y-base.nx*d+base.ny*(h-base.h*.5)
end
local function stroke(s,e,base,u,v,h,t)
    local x,y=point(base,u,h)
    local xx,yy=point(base,v,h)
    return e:brush(s,nil,x,y,xx,yy,.84,true,t or 0)
end
local function rectAt(rows,x)
    for _,q in ipairs(rows) do if math.abs(x-q.x)<q.w*.5-.00001 then return q end end
end

local s,c,edge,base=pose("actionbar",2)
local footY=base.y-base.h/2
assert(stroke(s,edge,base,.25,.58,.7))
assert(near(c.drift,.86) and not s.runoff.actionbar[1].furrow,
    "a painted stroke must push the touched dry sand into its own terminal berm")
assert(c.furrow and near(total(c.furrow.cuts),total(c.furrow.piles)) and total(c.furrow.piles)>.04,
    "the endpoint mound must contain the actual excavated grains")
edge:draw(s,light,settings,.1,false)
local cuts=drawn(edge,"sandFurrowBase")
local pile=assert(drawn(edge,"sandBerm")[1],"displaced grains must make a separate grounded mound")
local far=assert(rectAt(cuts,point(base,.09,.7)))
local middle=assert(rectAt(cuts,point(base,.45,.7)))
assert(near(far.h,base.h) and middle.h<far.h*.65 and near(middle.y-middle.h/2,footY),
    "only the touched part of the issued dune silhouette may drop")
assert(far.t.uv and middle.t.uv and math.abs(middle.t.uv[2]-middle.t.uv[1])<.9
    and near(pile.x,point(base,.58,.7),.8) and near(pile.y-pile.h/2,footY),
    "clipped source art and the mound must sit at the physical stroke end")
local previous=total(c.furrow.piles)
assert(stroke(s,edge,base,.58,.72,.7,.15))
edge:draw(s,light,settings,.16,false)
local deposits=drawn(edge,"sandBerm")
assert(#deposits==1 and near(deposits[1].x,point(base,.72,.7),.8) and total(c.furrow.piles)>previous,
    "one continuous stroke must push the same berm forward between polls")
assert(stroke(s,edge,base,.72,.39,.45,.22))
edge:draw(s,light,settings,.23,false)
deposits=drawn(edge,"sandBerm")
assert(#deposits==1 and near(deposits[1].x,point(base,.39,.45),.8),
    "reversing the pointer must push the endpoint back through the cut")
assert(not drawn(edge,"brushSpray")[1] and not drawn(edge,"sandSlide")[1],"reduced motion keeps the quiet silhouette")
local saved=A.saveState(s)
local sc=saved.runoff.actionbar[2]
assert(sc.furrow and sc.furrow.cuts~=c.furrow.cuts and sc.furrow.piles~=c.furrow.piles)
local repeated=A.restoreState(saved,5)
local fc=repeated.runoff.actionbar[2].furrow
assert(fc and near(fc.at,c.furrow.at) and near(total(fc.cuts),total(c.furrow.cuts)) and near(total(fc.piles),total(c.furrow.piles)),
    "reload must preserve the excavated profile and its berm independently")
local before=total(fc.cuts)/repeated.runoff.actionbar[2].drift
A.advanceRunoff(repeated,2,1,0,0)
assert(near(total(fc.cuts)/repeated.runoff.actionbar[2].drift,before),"still air cannot close a cut")

-- Two identical sand shelves get the same weather apart from its direction.
-- Both erode; only the first unfilled cells facing the moving air can gain
-- against that common proportional erosion in a sufficiently short step.
for _,wind in ipairs({-1,1}) do
    local moving=A.restoreState(saved,5)
    moving.wind,moving.windX,moving.blow,moving.sandImpact=1,wind,1,.8
    local corner=moving.runoff.actionbar[2]
    local f=corner.furrow
    local a,b
    for i,depth in ipairs(f.cuts) do if depth>.0001 then a=a or i; b=i end end
    assert(b>a)
    local low,high=f.cuts[a],f.cuts[b]
    A.advanceRunoff(moving,.012,1,0,0)
    local l,h=f.cuts[a]/low,f.cuts[b]/high
    assert(wind>0 and l<h-.0001 or wind<0 and h<l-.0001,
        "moving sand must reach the current windward part of the cut first, including after reversal")
end
local legacy=sc.furrow
sc.furrow=nil
assert(not A.restoreState(saved,5).runoff.actionbar[2].furrow,"old dunes load with their original profile")
sc.furrow=legacy
sc.furrow.cuts[1],sc.furrow.piles[2],sc.furrow.piles[1],sc.furrow.peaks[1]=0/0,math.huge,1.8,"bad"
local clean=A.restoreState(saved,5).runoff.actionbar[2]
if clean.furrow then
    assert(A.finite(total(clean.furrow.cuts)) and total(clean.furrow.piles)<=clean.drift+.00001)
end

-- The two shores and curved shoulders use actual painted tangents in both
-- directions. A cursor can run past a footprint without dropping its berm
-- in empty screen space. The native clearance and the outer band still apply.
for _,key in ipairs(C.nativeContourKeys) do
    for _,id in ipairs({1,2}) do
        local world,corner,e,q=pose(key,id)
        local tx,ty=q.ny,-q.nx
        local direction=id==2 and 1 or -1
        local from,to=.5,.5+.76*direction
        assert(stroke(world,e,q,from,to,.32),"no painted contact on "..key)
        e:draw(world,light,settings,.1,false)
        local heaps=drawn(e,"sandBerm")
        assert(#heaps==1 and near(corner.drift,.86) and not world.runoff[key][3-id].furrow,
            "a stroke leaving "..key.." lost its local endwall")
        local heap=heaps[1]
        local delta=(heap.x-q.x)*tx+(heap.y-q.y)*ty
        assert(delta*direction>q.w*.20 and math.abs(delta)<q.w*.60+2,
            "endpoint escaped the painted shoulder on "..key)
        assert(e:clearQuad(heap.x,heap.y,heap.nx,heap.ny,heap.w,heap.h))
        local route
        for _,r in ipairs(e.routes) do if r.id==id then route=r end end
        local part=route.parts[1]
        if part.radius then
            local x,y=heap.x-heap.h*.5*heap.nx,heap.y-heap.h*.5*heap.ny
            local rx,ry=x-part.cx,y-part.cy
            local radius=math.sqrt(rx*rx+ry*ry)
            assert(near(rx/radius,heap.nx,.001) and near(ry/radius,heap.ny,.001)
                and radius>=part.radius-.001 and radius<=part.radius+2.11,
                "the berm must ground onto the local bezel or its existing painted tangent foot")
            assert(math.abs(heap.nx-q.nx)>.012)
            for _,side in ipairs({-1,1}) do
                local xx=x+heap.nx*heap.h+side*heap.ny*heap.w*.5-part.cx
                local yy=y+heap.ny*heap.h-side*heap.nx*heap.w*.5-part.cy
                assert(math.sqrt(xx^2+yy^2)<part.radius+e.profile.reach+.001)
            end
        end
    end
end
-- Push back toward the fixed north marker. Check the actual swept angle
-- of every vertex, including the berm corner closest to the compass point.
local fixed=dofile("tests/historical/minimap_fixture.lua")(A)
for id=1,2 do
    local world,corner,e,q=pose("minimap",id,fixed)
    assert(stroke(world,e,q,.5,id==1 and 1.26 or -.26,.32))
    e:draw(world,light,settings,.1,false)
    local heap=assert(drawn(e,"sandBerm")[1])
    local part=e.routes[id].parts[1]
    for _,v in ipairs({-.5,.5}) do for _,u in ipairs({-.5,.5}) do
        local x=heap.x+heap.nx*heap.h*v+heap.ny*heap.w*u-part.cx
        local y=heap.y+heap.ny*heap.h*v-heap.nx*heap.w*u-part.cy
        local angle=math.atan2(y,x)%(2*math.pi)
        local clear=false
        for _,seg in ipairs(e.geom.segments) do if seg.r and angle>=seg.a and angle<=seg.b then clear=true end end
        assert(clear,"the whole endwall must fit between the fixed compass markers")
    end end
end
bar.layout{count=1,horizontal=false,endcaps=false,paging=false}
bar.contour(A,edges.actionbar)
for id=1,2 do
    local world,corner,e,q=pose("actionbar",id)
    assert(stroke(world,e,q,.5,id==1 and .96 or .04,.32))
    e:draw(world,light,settings,.1,false)
    local heap=assert(drawn(e,"sandBerm")[1])
    local middle=(e.geom.rim.left+e.geom.rim.right)/2
    assert((heap.x-middle)*(id==1 and -1 or 1)>=heap.w*.5-.001 and not world.runoff.actionbar[3-id].furrow,
        "an endwall on a one-button bar crossed into the undisturbed opposite pocket")
end
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
MinimapCompassTextureUnderlay.visible=true
C.facing=0
local world,corner,map,q=pose("minimap",1,dofile("tests/historical/minimap_fixture.lua")(A))
settings.reduced=false
corner.sandToe,corner.slipScar,corner.slipMass,corner.slipP=.107,.11,.11,.53
map:draw(world,light,settings,0,false)
assert(stroke(world,map,q,.33,.58,.7))
map:draw(world,light,settings,.1,false)
local toe,slide=assert(drawn(map,"sandToe")[1]),assert(drawn(map,"sandSlide")[1])
C.facing=.000001; map:guardCompass()
assert(toe.shown and slide.shown,"a tiny compass turn must preserve the supported avalanche on a carved dune")
C.facing=math.atan2(q.y+.012*map.geom.height,q.x); map:guardCompass()
for _,row in ipairs({"sandToe","sandSlide","sandFurrowBase","sandFurrowCrest","sandBerm"}) do
    assert(#drawn(map,row)==0,"a moving marker cannot leave detached "..row)
end
print("Directional painted furrows, conserved endpoint berms, native rims, reversed wind and reload checked.")
