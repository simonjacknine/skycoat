local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local edge=A.runtime.edges.actionbar
local light,opts={}, {effekt=3,reduced=false,blitz=false}
A.mixLight(light,720,true)
local function shown(family,slot)
    local q=edge.pool[family] and edge.pool[family][slot]
    return q and q.shown and q.pass==edge.pass and q
end
local function draw(s,loop) edge:draw(s,light,opts,0,loop) end
local comparedProfiles=false
for level=1,3 do
    local s=A.newState(1701)
    local maximum=0
    for i=1,200 do
        A.advance(s,720,"snow",level,1,.1,true,-14)
        if i%10==0 then
            draw(s)
            local count,positions=0,{}
            for slot=1,6 do
                local q=shown("icicle",slot)
                if q then
                    assert(edge:clearQuad(q.x,q.y,q.nx,q.ny,q.w,q.h))
                    for _,x in ipairs(positions) do assert(math.abs(q.x-x)>=12) end
                    count=count+1
                    positions[count]=q.x
                end
            end
            maximum=math.max(maximum,count)
            if count==6 and not comparedProfiles then
                local c=s.runoff.actionbar[1]
                local ice,cycle=c.iceBranches[2].icicle,c.iceBranches[2].iceCycle
                for tier=1,3 do
                    opts.effekt=tier
                    draw(s)
                    for slot=1,6 do
                        assert(edge.pool.icicle[slot].shown==(slot<=2*tier),
                            "effect intensity did not select distinct hooks on the same frozen rail")
                    end
                    assert(c.iceBranches[2].icicle==ice and c.iceBranches[2].iceCycle==cycle)
                end
                comparedProfiles=true
            end
        end
    end
    assert(maximum==2*level,"unexpected number of distinct hooks for snow level "..level)
end
assert(comparedProfiles)

local function observe(s)
    local corner=s.runoff.actionbar[1]
    local last,poses={},{}
    local detached,changes=0,0
    local reloadedBranch=false
    for i=1,1100 do
        A.advanceRunoff(s,.05,.1,0,0,.95)
        draw(s)
        for lane=1,3 do
            local b=lane==1 and corner or corner.iceBranches[lane-1]
            local slot=2*lane-1
            local q=shown("icicle",slot)
            local prev=last[lane]
            if q then
                local y=q.y+q.h*.5
                if prev and prev.cycle==b.iceCycle then
                    assert(prev.x==q.x and math.abs(prev.y-y)<.00001,"growing hook moved")
                else
                    if prev then assert(prev.x~=q.x,"new generation reused an exposed hook"); changes=changes+1 end
                    last[lane]={x=q.x,y=y,cycle=b.iceCycle}
                    poses[#poses+1]=("%d/%d/%.2f/%.2f"):format(lane,b.iceCycle,q.x,y)
                end
            elseif b.iceDrop then
                local shard=shown("fallingIce",slot)
                if shard and prev then
                    assert(b.dropCycle==prev.cycle and shard.x==prev.x)
                    assert(shard.y+shard.h*.5<=prev.y+.00001)
                    assert(edge:clearQuad(shard.x,shard.y,shard.nx,shard.ny,shard.w,shard.h))
                    if b.dropP==0 then
                        assert(math.abs(shard.y+shard.h*.5-prev.y)<.00001)
                        -- The capture renderer must start the same fracture on the same hook.
                        draw(s,true)
                        local replay=assert(shown("fallingIce",slot))
                        assert(replay.x==prev.x)
                        draw(s)
                        if lane>1 and not reloadedBranch then
                            local copy=A.restoreState(A.saveState(s),23)
                            local restored=copy.runoff.actionbar[1].iceBranches[lane-1]
                            assert(restored.iceDrop and restored.dropCycle==b.dropCycle and restored.drop==b.drop)
                            local x,y,w,h,variant=shard.x,shard.y,shard.w,shard.h,shard.paletteIndex
                            draw(copy)
                            local fragment=assert(shown("fallingIce",slot))
                            assert(fragment.x==x and fragment.y==y and fragment.w==w and fragment.h==h)
                            assert(fragment.paletteIndex==variant)
                            draw(s)
                            reloadedBranch=true
                        end
                        detached=detached+1
                    end
                end
            end
        end
    end
    assert(detached>=3 and changes>=3 and reloadedBranch)
    return table.concat(poses," ")
end
local function winter(seed)
    local state=A.newState(seed)
    A.advance(state,720,"snow",3,1,.1,true,-14)
    state.surfaceC,state.cold=-14,1
    return state
end
local snow=winter(1701)
local saved=A.saveState(snow)
local places=observe(snow)
assert(observe(A.restoreState(saved,23))==places,"reloaded hooks or fracture sequence changed")
assert(observe(winter(1737))~=places,"different seeds produced the same sequence of hook positions")

-- A brush on a tributary bead reaches only that catchment. Its generation
-- and the other hanging drops survive the save even between model steps.
local corner=snow.runoff.actionbar[1]
local branch=corner.iceBranches[1]
branch.icicle,branch.tipWater,branch.iceDrop,branch.drop=.07,.002,nil,0
local primary=corner.tipWater
draw(snow)
local bead=assert(shown("icicleTip",3))
assert(A.displace(snow,"actionbar","outer","tipWater",bead.routeID,1,bead.parcelSerial)=="water")
assert(branch.tipWater==0 and corner.tipWater==primary)
local copy=A.restoreState(A.saveState(snow),91)
assert(copy.runoff.actionbar[1].iceBranches[1].iceCycle==branch.iceCycle)
local left,right=unpack(copy.runoff.actionbar)
left.movingIcicles,right.movingIcicles=true,true
local melting,wet=left.iceBranches[1],right.iceBranches[1]
melting.icicle,melting.tipWater,melting.tipSteam=.06,.002,.9
wet.icicle,wet.tipWater,wet.outlet=0,0,.03
local solid,drip=left.iceBranches[2],right.iceBranches[2]
solid.icicle,solid.drop,solid.dropP,solid.iceDrop=0,.08,.2,true
drip.drop,drip.dropP,drip.tipOrigin,drip.iceDrop=.006,.2,.04,nil
draw(copy)
for family,slot in pairs({icicle=3,icicleTip=3,icicleSteam=3,lipWater=4,fallingIce=5,overflow=6}) do
    assert(shown(family,slot),"missing tributary sample for "..family)
end
opts.effekt=1
draw(copy)
for _,family in ipairs({"icicle","icicleTip","icicleSteam","lipWater","fallingIce","overflow"}) do
    for slot,q in pairs(edge.pool[family]) do
        assert(slot<=2 or not q.shown,"old "..family.." survived a profile change")
    end
end
assert(solid.dropP==.2 and drip.dropP==.2 and melting.tipWater==.002 and wet.outlet==.03)
opts.effekt=3

local legacy=A.saveState(snow)
local old=legacy.runoff.actionbar[1]
old.iceCycle,old.iceBranches,old.iceDrop,old.drop,old.icicle=nil,nil,nil,0,.08
draw(A.restoreState(legacy,23))
assert(shown("icicle",1).x==edge.routes[1].pendantX,"an older save moved its existing ice")
local map=dofile("tests/contour_reference_fixture.lua")(A)
local narrow=map.routes[2]
assert(#narrow.pendantHooks==1)
for cycle=1,3 do
    local c=copy.runoff.minimap[2]
    c.iceCycle,c.icicle=cycle,.08
    map:draw(copy,light,opts,0,false)
    local body=map.pool.icicle[2]
    assert(body.shown and body.x==narrow.pendantX,"a sole clear outlet must stay usable")
end
print("Snow intensity, distinct frozen hooks, fixed growth, fracture replay and local brush ownership checked.")
