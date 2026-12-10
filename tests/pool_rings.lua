local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local light,opts={}, {effekt=2,blitz=false,reduced=false}
A.mixLight(light,720,true)
local edge=A.runtime.edges.actionbar
local function basin(pool,ice,id)
    local s=A.newState(1701)
    A.advance(s,720,"clear",nil,1,0,true)
    A.restoreRunoff(s)
    -- At equilibrium neither freeze, melt nor evaporation obscures the ledger.
    s.surfaceC,s.runoffActive=0,1
    local c=s.runoff.actionbar[id or 1]
    c.pool,c.glaze=pool,ice or 0
    return s,c
end
local function approach(c,water,snow,ice,p)
    c.serial=c.serial+1
    local b={serial=c.serial,shape=541*c.serial,p=p or .9999,water=water,snow=snow or 0,ice=ice or 0}
    c.packets[#c.packets+1]=b
    return b
end
local function tick(s,dt) A.advanceRunoff(s,dt or .05,0,0,0) end
local function draw(s,loop) edge:draw(s,light,opts,0,loop or false) end
local function waves(id,serial,view)
    local all={}
    for _,family in ipairs({"poolRing","poolRingNext"}) do
        for _,q in pairs((view or edge).pool[family] or {}) do
            if q.shown and q.routeID==id and (not serial or q.parcelSerial==serial) then all[#all+1]=q end
        end
    end
    return all
end

local s,c=basin(0)
local first=approach(c,.14)
tick(s); draw(s)
assert(#c.packets==0 and c.pool==.14 and #waves(1)==0,"a first drop on bare metal can only form the pool")
local second=approach(c,.14)
draw(s)
assert(#waves(1)==0 and edge.pool.runnel[1].shown,"a wave cannot start while its bead is still on the route")
tick(s); draw(s)
local ring=waves(1,second.serial)
assert(#ring>0,"landing a second liquid parcel in the standing pool must issue its own ring")
draw(s,true)
assert(#waves(1,second.serial)==#ring,"the capture pass omitted the same pool impact")
draw(s)
local water=assert(edge.pool.basin[1])
assert(c.pool==.28 and water.shown and #waves(1,first.serial)==0 and #waves(2)==0)
local phases={}
local brightest,late=0,0
for i=1,28 do
    for _,q in ipairs(waves(1,second.serial)) do
        local _,_,shape,phase=q.asset:find("^PoolRing(%d)(%d)$")
        assert(shape==water.asset:match("^FlowPuddle(%d)$") and q.t.blend=="BLEND")
        assert(q.x==water.x and q.y==water.y and q.w==water.w and q.h==water.h
            and q.nx==water.nx and q.ny==water.ny and q.flip==water.flip,
            "ring phases must retain the actual landing pool's outline and orientation")
        assert(edge:clearQuad(q.x,q.y,q.nx,q.ny,q.w,q.h))
        phases[phase]=true
        if i<=9 then brightest=math.max(brightest,q.alpha) else late=math.max(late,q.alpha) end
    end
    tick(s); draw(s)
end
assert(phases["1"] and phases["2"] and phases["3"] and phases["4"] and brightest>late and #waves(1)==0,
    "the real landing must expand through the meniscus and damp to rest")
local dry,bare=basin(0)
approach(bare,.13); approach(bare,.12)
tick(dry); draw(dry)
assert(bare.pool==.25 and #waves(1)==0,"simultaneous beads cannot reflect on a pool they are only now forming")
local ordered,corner=basin(0)
local travel=A.runoffTimes.actionbar[1]
-- Reverse queue order and let a later parcel overtake its neighbour inside
-- one update. The earlier arrival wets the site for the actual later one.
local later=approach(corner,.14,0,0,1-.21/travel)
local earlier=approach(corner,.10,0,0,1-.035/travel)
tick(ordered,.25); draw(ordered)
assert(corner.poolSeed==earlier.shape and #waves(1,later.serial)>0 and #waves(1,earlier.serial)==0)
assert(math.abs(corner.ripples[1].age-.04)<.00001,"impact time must include the fraction after crossing")

local many,pocket=basin(.30,nil,2)
local a=approach(pocket,.10); tick(many)
approach(pocket,.13); tick(many)
local b=approach(pocket,.12); tick(many,.23)
-- The third landing happened directly after launch at the beginning of the
-- preceding step. Let the next two impacts be clearly separated in time.
tick(many,.13)
local d=approach(pocket,.13); tick(many)
tick(many,.13)
local e=approach(pocket,.13); tick(many); draw(many)
assert(#pocket.ripples==2 and #waves(2,d.serial)>0 and #waves(2,e.serial)>0
    and #waves(2,a.serial)==0 and #waves(2,b.serial)==0,
    "only the two newest separated arrivals may remain on one route")
opts.reduced=true; draw(many)
assert(#waves(2)==0 and edge.pool.basin[2].shown,"reduced motion keeps the standing water calm")
opts.reduced=false
local restored=A.restoreState(A.saveState(many),811)
draw(restored); assert(#waves(2)==0,"a restored pool must not manufacture a new landing")
assert(A.displace(many,"actionbar","outer","pool",2,1)=="water")
draw(many); assert(#waves(2)==0)
approach(pocket,.14); tick(many); draw(many)
assert(#waves(2)==0,"re-wetting a wiped basin must not replay old ripples")

local frozen,shelf=basin(0,.52)
approach(shelf,.14); tick(frozen); draw(frozen)
assert(#waves(1)==0,"a wet parcel on a lens of ice has no receiving liquid at impact")
local solid,bank=basin(.33)
approach(bank,0,.13); tick(solid); draw(solid)
assert(bank.footSnow==.13 and #waves(1)==0)
local iced=approach(bank,0,0,.17)
tick(solid,.2); draw(solid)
assert(iced.p<1 and #waves(1)==0,"an adhered ice bead cannot disturb a pool")
local full,lip=basin(0)
lip.pool=.44+.24*lip.grain
local before=lip.pool
approach(lip,.19)
local detached
for i=1,28 do
    tick(full); draw(full)
    if lip.drop>0 then
        assert(not lip.solidDrop and math.abs(lip.pool+lip.outlet+lip.drop-before-.19)<.000001,
            "a shedding pool must charge its real overflow for the detached drop exactly once")
        detached=true; break
    end
end
assert(detached and #waves(1)>0)
local target=A.runtime.edges.target
local narrow=basin(0)
local receiver=narrow.runoff.target[1]
receiver.pool,receiver.poolSediment=.63,.04
local targetBead=approach(receiver,.14)
tick(narrow); target:draw(narrow,light,opts,0,false)
local targetWater=target.pool.basin and target.pool.basin[1]
assert(targetWater and targetWater.shown and #waves(1,targetBead.serial,target)>0,
    "a full target pool must fit on its exposed lower lip and receive the falling drop")
local fan=assert(target.pool.sandWashPool[1])
assert(fan.shown and fan.x==targetWater.x and fan.w==targetWater.w and fan.h==targetWater.h)
assert(targetWater.w>=18 and targetWater.h>=5 and target:clearQuad(targetWater.x,targetWater.y,
    targetWater.nx,targetWater.ny,targetWater.w,targetWater.h))
local tx,ty,tnx,tny=A.runoffPoint(target.routes[1],1)
assert(math.abs(targetWater.x-tx-tnx*targetWater.h*.5)<.00001
    and math.abs(targetWater.y-ty-tny*targetWater.h*.5)<.00001,
    "a restricted receiver must stay at the same native endpoint")
-- A turn between material frames can move a compass marker into the
-- receiving basin while a shorter, still-liquid arc is individually clear.
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
MinimapCompassTextureUnderlay.visible=true
C.facing=0; C.layout("EDIT_MODE_LAYOUTS_UPDATED")
local map=dofile("tests/contour_reference_fixture.lua")(A)
local rotating=basin(0)
local west=rotating.runoff.minimap[1]
west.pool,west.glaze=.34,.095
local arrival=approach(west,.13)
tick(rotating,.065)
map:draw(rotating,light,opts,0,false)
assert(map.pool.basin[1].shown and #waves(1,arrival.serial,map)>0)
C.facing=math.rad(2); map:guardCompass()
assert(not map.pool.basin[1].shown and not map.pool.glaze[1].shown)
assert(#waves(1,arrival.serial,map)==0,"a moving compass must hide every reflection with its supporting pool")
print("Real arrivals produce a finite, route-bound wave in an existing liquid meniscus.")
