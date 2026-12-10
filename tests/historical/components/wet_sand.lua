local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=dofile("tests/historical/contour_fixture.lua")(C)
local function close(a,b) return math.abs(a-b)<.000001 end
local function tick(s,kind,level,dt) A.advance(s,720,kind,level,1,dt,true,"unlocated") end
local function run(s,seconds,kind,level)
    for i=1,math.floor(seconds*20+.5) do tick(s,kind,level,.05) end
end
local function seedBank()
    local s=A.newState(1701)
    run(s,22,"sand",3)
    local lee=s.windX<0 and 1 or 2
    run(s,2.4,"clear")
    return s,lee
end
local function wet(c) return c.sandWet[1]+c.sandWet[2] end
local function carried(c)
    local total=c.poolSediment
    for _,b in ipairs(c.packets) do total=total+(b.sediment or 0) end
    return total
end
local function valid(c)
    for _,v in ipairs({c.drift,c.slipMass,c.sandToe,c.sandWet[1],c.sandWet[2],c.sandRim[1],c.sandRim[2],c.poolSediment}) do
        assert(A.finite(v) and v>=0 and v<=1.000001,"invalid local grain mass")
    end
    assert(wet(c)+c.slipMass+c.sandToe<=c.drift+.000001,"one grain is in two dune shares")
end
local world,lee=seedBank()
local c=world.runoff.actionbar[lee]
assert(c.sandWet and c.sandRim and c.poolSediment==0,"a dune needs two separately bonded patches and a real receiving basin")
local initial=c.drift
local first,second,loose,mud,single,both
for t=1,99 do
    tick(world,"rain",1,.05)
    valid(c)
    local a,b=c.sandWet[1],c.sandWet[2]
    if not first and math.max(a,b)>.002 and math.min(a,b)<.00001 then
        first=t; single=A.saveState(world)
        assert(c.drift>initial*.94 and carried(c)==0,"the first drops must wet sand in place")
        assert(c.sandRim[1]+c.sandRim[2]==0,"growing wet patches cannot have a retreating rim")
    end
    if math.min(a,b)>.001 and not second then second=t; both=A.saveState(world) end
    if wet(c)>.003 and c.slipMass>.001 then loose=true end
    if carried(c)>.001 and not mud then mud=t end
end
assert(first and second and second>first+1 and loose,"the first damp spot must leave its dry neighbour free to roll")
assert(mud and mud>second,"an ochre flow needs sustained liquid runoff")

-- A wet brush pass moves only part of the bonded patch. A dry pass can
-- take the loose material beside it while both bonded cores still cling.
local brushed=A.restoreState(both,77)
local bc=brushed.runoff.actionbar[lee]
local p=bc.sandWet[1]>bc.sandWet[2] and 1 or 2
local before,other,looseBefore=bc.sandWet[p],bc.sandWet[3-p],bc.drift-wet(bc)
local kind,amount=A.displace(brushed,"actionbar","outer","drift",lee,.5,p)
assert(kind=="sand" and amount>0 and amount<before*.5 and close(bc.sandWet[p],before-amount))
assert(bc.sandWet[3-p]==other and close(bc.drift-wet(bc),looseBefore))
local bonded=wet(bc)
kind,amount=A.displace(brushed,"actionbar","outer","drift",lee,1)
assert(kind=="sand" and close(amount,looseBefore) and close(bc.drift,bonded) and wet(bc)==bonded)
valid(bc)

-- A single emitted packet can be traced from its real source to this
-- very outlet. Rain-free bare metal has no source of coloured sediment.
local transport=A.restoreState(both,7)
local tc=transport.runoff.actionbar[lee]
local load,landed,serial,launch,packetSave,accounted
transport.sandImpact,transport.groundSand,transport.blow=0,0,0
transport.rain,transport.fall,transport.cold=1,0,0
for t=1,220 do
    local beforeDrift,beforeCarried=tc.drift,carried(tc)
    A.advanceRunoff(transport,.05,1,0,0)
    valid(tc)
    local increase=carried(tc)-beforeCarried
    if increase>.005 and not serial then
        local b=tc.packets[#tc.packets]
        load,serial,launch=b.sediment,b.serial,t
        assert(load>0 and close(increase,load) and beforeDrift-tc.drift>=increase-1e-8,"wash must debit the dune that supplied it")
        assert(close(beforeDrift*math.exp(-.012*.05)-tc.drift,load) or beforeDrift-tc.drift-load<.001)
        packetSave=A.saveState(transport)
    end
    if serial and tc.poolSediment>.001 and not landed then landed=t; accounted=tc.poolSediment end
end
assert(landed and landed>launch+10 and accounted>=load-.00001,"the basin receives actual sediment only on arrival")
local empty=A.newState(190); run(empty,25,"rain",3)
for _,pair in pairs(empty.runoff) do for _,corner in ipairs(pair) do
    assert(corner.drift==0 and wet(corner)==0 and carried(corner)==0,"clean rain invented ochre sand")
end end

local dry=A.restoreState(both,9)
local dc=dry.runoff.actionbar[lee]
run(dry,3.8,"clear")
assert(dc.sandRim[1]+dc.sandRim[2]>.004 and wet(dc)<wet(c),"a receding wet patch must leave a narrow drying line")
local rimSave=A.saveState(dry)
run(dry,34,"clear")
assert(wet(dc)<.0003 and dc.sandRim[1]+dc.sandRim[2]<.0003,"the short-lived drying line persisted")
for _,pack in ipairs({both,packetSave,rimSave}) do
    local copy=A.restoreState(pack,70)
    local otherCopy=A.restoreState(A.saveState(copy),75)
    local a,b=copy.runoff.actionbar[lee],otherCopy.runoff.actionbar[lee]
    for i=1,2 do assert(a.sandWet[i]==b.sandWet[i] and a.sandRim[i]==b.sandRim[i]) end
    assert(carried(a)==carried(b))
    run(copy,3,"rain",2); run(otherCopy,3,"rain",2)
    assert(wet(a)==wet(b) and a.drift==b.drift and carried(a)==carried(b))
    tick(copy,"rain",3,21600); valid(a)
end
local corrupted=A.saveState(transport)
local old=corrupted.runoff.actionbar[lee]
old.sandWet,old.sandRim,old.poolSediment={1,1},{0/0,"x"},math.huge
if old.packets[1] then old.packets[1].sediment=-1 end
valid(A.restoreState(corrupted,8).runoff.actionbar[lee])
old.sandWet,old.sandRim,old.poolSediment=nil,nil,nil
for _,b in ipairs(old.packets) do b.sediment=nil end
local legacy=A.restoreState(corrupted,8).runoff.actionbar[lee]
assert(legacy.drift==old.drift and wet(legacy)==0 and carried(legacy)==0)

local light,opts={}, {effekt=3,reduced=false,blitz=false}
A.mixLight(light,720,true)
local edges=bar.contours(A)
local function shown(e,family,i)
    local q=e.pool[family] and e.pool[family][i]
    return q and q.shown and q
end
local function draw(e,s) e:draw(s,light,opts,0,false) end
local function patchQuads(e,s,id,family)
    draw(e,s)
    local base=assert(shown(e,"sandDrift",id))
    local quads={}
    for i=1,2 do
        local q=shown(e,family,(id-1)*2+i)
        if q then
            assert(q.x==base.x and q.y==base.y and q.w==base.w and q.h==base.h
                and q.nx==base.nx and q.ny==base.ny and q.flip==base.flip,"wet ink left its painted dune")
            assert(q.routeID==id and q.sandPatch==i and e:clearQuad(q.x,q.y,q.nx,q.ny,q.w,q.h))
            quads[#quads+1]=q
        end
    end
    return quads
end
local view=A.restoreState(both,5); local edge=edges.actionbar
local q=patchQuads(edge,A.restoreState(single,3),lee,"sandWet")
assert(#q==1,"the first drop must leave the adjacent patch visibly dry")
run(view,.8,"rain",1)
q=patchQuads(edge,view,lee,"sandWet")
assert(#q==2 and q[1].asset~=q[2].asset and q[1].alpha>0 and q[2].alpha>0)
local patch=q[1]
local oldAlpha=patch.alpha
opts.reduced=true
assert(#patchQuads(edge,view,lee,"sandWet")==2 and patch.alpha==oldAlpha)
assert(#patchQuads(edge,A.restoreState(rimSave,3),lee,"sandDryRim")>=1)
opts.reduced=false
local pictured=A.restoreState(packetSave,4)
local pc=pictured.runoff.actionbar[lee]
local travel,fan=false,false
for j=1,170 do
    draw(edge,pictured)
    for _,stamp in pairs(edge.pool.sandWash or {}) do
        if stamp.shown and stamp.routeID==lee and stamp.parcelSerial==serial then
            travel=true
            assert(stamp.routeID==lee and stamp.asset=="SandWash" and stamp.t.blend=="BLEND")
            assert(edge:clearQuad(stamp.x,stamp.y,stamp.nx,stamp.ny,stamp.w,stamp.h))
        end
    end
    local pool=shown(edge,"sandWashPool",lee)
    if pool then
        local water=assert(shown(edge,"basin",lee))
        assert(pc.poolSediment>0 and pool.x==water.x and pool.y==water.y and pool.w==water.w and pool.h==water.h)
        fan=true; break
    end
    A.advanceRunoff(pictured,.05,1,0,0)
end
assert(travel and fan,"the same water must issue a contour streak and deliver sand into its receiving pool")
opts.reduced=true; draw(edge,pictured)
for _,stamp in pairs(edge.pool.sandWash or {}) do assert(not stamp.shown,"moving sediment survived reduced motion") end
assert(shown(edge,"sandWashPool",lee),"reduced motion hid the settled basin sediment")

-- Cross only the painted part of the damp patch, a moving streak and its
-- receiving fan. Each hits the corresponding local material exactly once.
local function isolateAndSweep(e,s,selected)
    for _,group in pairs(e.pool) do
        for _,q in pairs(group) do if q~=selected then q.shown=false; q.t:Hide() end end
    end
    for row=1,8 do
        local lift=(.5-(row-.5)/8)*selected.h
        local x,y=selected.x+selected.nx*lift,selected.y+selected.ny*lift
        local dx,dy=selected.ny*selected.w*.5,-selected.nx*selected.w*.5
        if e:brush(s,nil,x-dx,y-dy,x+dx,y+dy,.5,true,0) then return true end
    end
end
local selected=assert(shown(edge,"sandWashPool",lee))
local mudBefore,liquidBefore=pc.poolSediment,pc.pool
assert(isolateAndSweep(edge,pictured,selected))
assert(close(pc.poolSediment,mudBefore*.5) and close(pc.pool,liquidBefore*.5))
opts.reduced=false
q=patchQuads(edge,view,lee,"sandWet")
local corner=view.runoff.actionbar[lee]
local mark=q[1].sandPatch
local bondedBefore,nearby,bulk=corner.sandWet[mark],corner.sandWet[3-mark],corner.drift
assert(isolateAndSweep(edge,view,q[1]))
assert(corner.sandWet[mark]<bondedBefore and corner.sandWet[mark]>bondedBefore*.5
    and close(bulk-corner.drift,bondedBefore-corner.sandWet[mark]) and corner.sandWet[3-mark]==nearby)
local travelling=A.restoreState(packetSave,4)
for i=1,12 do A.advanceRunoff(travelling,.05,1,0,0) end
draw(edge,travelling)
local source
for _,stamp in pairs(edge.pool.sandWash or {}) do
    if stamp.shown and stamp.routeID==lee and stamp.parcelSerial==serial then selected=stamp end
end
for _,b in ipairs(travelling.runoff.actionbar[lee].packets) do if b.serial==serial then source=b end end
assert(source and selected and selected.asset=="SandWash")
local water,silt=source.water,source.sediment
assert(isolateAndSweep(edge,travelling,selected))
assert(close(source.water,water*.5) and close(source.sediment,silt*.5))

-- Sweep each measured path including its small turns. Every vertex of
-- the ochre stroke must fit on this actual tangent in the 22-unit band.
local poses=A.newState(1701)
A.restoreRunoff(poses,nil)
for key in pairs(edges) do
    local e=edges[key]
    for _,corner in ipairs(poses.runoff[key]) do
        corner.packets={{p=0,water=.16,ice=0,snow=0,sediment=.12,shape=10,serial=1}}
    end
    local checked={}
    for z=1,41 do
        for _,corner in ipairs(poses.runoff[key]) do corner.packets[1].p=z/42 end
        draw(e,poses)
        for _,q in pairs(e.pool.sandWash or {}) do
            if q.shown then
                local route
                for _,r in ipairs(e.routes) do if r.id==q.routeID then route=r; break end end
                local distance=q.washP*route.length
                local x,y,nx,ny,open=A.runoffPoint(route,q.washP)
                assert(open and close(q.nx,nx) and close(q.ny,ny) and close((q.x-x)*ny-(q.y-y)*nx,0))
                local part
                for _,piece in ipairs(route.parts) do if distance<=piece.from+piece.length then part=piece; break end end
                for _,side in ipairs({-1,1}) do for _,height in ipairs({-1,1}) do
                    local vx=q.x+nx*height*q.h*.5+ny*side*q.w*.5
                    local vy=q.y+ny*height*q.h*.5-nx*side*q.w*.5
                    local depth
                    if part.radius then
                        depth=part.normal*(math.sqrt((vx-part.cx)^2+(vy-part.cy)^2)-part.radius)
                    else
                        depth=(vx-part.x1)*nx+(vy-part.y1)*ny
                        local t=(vx-part.x1)*part.tx+(vy-part.y1)*part.ty
                        assert(t>=-.00001 and t<=part.length+.00001,"streak cut across a corner")
                    end
                    assert(depth>=-.00001 and depth<=22.00001,"sediment left the rim on "..key)
                end end
                checked[route.id]=true
            end
        end
    end
    assert(next(checked),"no exposed sediment route on "..key)
end
print("Separate wet dune patches, cohesive sand, local dry trickles, conserved ochre runoff, drying rims and reload checked.")
