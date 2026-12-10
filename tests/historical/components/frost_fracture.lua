local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local function cold(s,dt,materialOnly)
    A.advance(s,720,"frost",3,1,dt,true,-18,nil,materialOnly)
end
local function releases(seed)
    local s=A.newState(seed)
    local first,second,shape1,shape2
    local firstTimes={}
    for tick=1,1700 do
        cold(s,.1)
        for i,site in ipairs(s.sites.frost) do
            if site.shardAge==0 then
                assert(site.mass==0 and site.regrowIn>0 and site.shardShape==site.shape and site.shardMass>.12)
                firstTimes[i]=firstTimes[i] or tick
                if i==1 then
                    if first then second,shape2=tick,site.shardShape
                    else first,shape1=tick,site.shardShape end
                end
            end
        end
        if second then break end
    end
    local staggered=false
    for _,tick in pairs(firstTimes) do if tick~=first then staggered=true end end
    assert(first and second and second>first and shape1~=shape2 and staggered)
    return first,second
end
local first,second=releases(1701)
local repeatFirst,repeatSecond=releases(1701)
assert(repeatFirst==first and repeatSecond==second)
local otherFirst,otherSecond=releases(9201)
assert(first~=otherFirst or second~=otherSecond)

local s=A.newState(1701)
for i=1,280 do cold(s,.1) end
local edge,inside=A.runtime.edges.tracker,A.runtime.surfaces.tracker
local opt,light={effekt=2,reduced=false},{}
A.mixLight(light,720,true)
local function draw()
    edge:draw(s,light,opt,s.flow,false)
    inside:draw(s,light,opt,s.flow,false)
end
local function shown(family,i)
    local r=edge.pool[family] and edge.pool[family][i]
    return r and r.shown and r
end
draw()
local slot,body
for i,r in pairs(edge.pool.ice) do
    if r.shown and r.ny<.1 and s.sites.frost[i].fractureIn and inside.frost[i].alpha>0 then
        slot,body=i,r; break
    end
end
assert(body,"fixture needs a mature exposed crystal with room to fall")
local site=s.sites.frost[slot]
local originalShape=site.shape
local x,y=body.x,body.y
local snow,water=s.sites.snow[slot],s.sites.wet[slot]
snow.mass,snow.shape,water.ice,water.shape=.42,67,.23,93
assert(A.displace(s,"tracker","outer","snow",slot,1))
site.fractureIn=.005
cold(s,.01,true)
assert(site.mass==0 and site.shardAge==0 and s.wet==0 and s.melt==0)
assert(water.ice==.23 and water.shape==93 and snow.mass==.42 and A.brushedSite(s,"tracker","outer","snow",slot)==0)
draw()
assert(not body.shown and inside.frost[slot].alpha==0)
local f=slot*2
local part=shown("frostShard",f) or shown("frostShard",f-1)
assert(part and part.paletteGroup==A.weatherPalettes.fallingIce and part.paletteSeed==originalShape)
edge:draw(s,light,opt,0,true)
assert(part.shown,"a preview must draw the same detached frost when given the same state")
assert(math.abs(part.x-x)<=body.w/2+.1 and math.abs(part.y-y)<=body.w/2+.1)
local fromY=part.y
A.advanceMotion(s,.26)
local regrow=site.regrowIn
draw()
assert(part.shown and part.y<fromY and site.regrowIn==regrow,"flight runs while the material clock is stopped")
local pausedX,pausedY=part.x,part.y
cold(s,1,true)
draw()
assert(part.x==pausedX and part.y==pausedY and site.regrowIn<regrow and site.shardAge==.26)
opt.reduced=true
draw()
assert(not part.shown,"reduced motion hides detached crystals")
opt.reduced=false
draw()
assert(part.shown)

local snapshot=A.saveState(s)
local copy=A.restoreState(snapshot,2)
local restored=copy.sites.frost[slot]
assert(restored.shardShape==originalShape and restored.shardAge==site.shardAge and restored.shardMass==site.shardMass)
assert(restored.regrowIn==site.regrowIn and restored.nextShape==site.nextShape and copy.frostShards==s.frostShards)
local g=edge.geom
local blocked={}
for k,v in pairs(g) do blocked[k]=v end
blocked.blocks={{left=-2000,right=2000,bottom=-2000,top=2000}}
assert(edge:bind(blocked))
draw()
assert(not part.shown,"a blocker over the source suppresses its fragments")
assert(edge:bind(g))
for i=1,130 do cold(s,.1,true); cold(copy,.1,true) end
assert(site.mass>.1 and site.shape~=originalShape and restored.shape==site.shape and restored.mass==site.mass)
draw()
assert(part.shown and part.x==pausedX and part.y==pausedY and inside.frost[slot].alpha>0)
A.advanceMotion(s,2)
draw()
assert(not site.shardAge and not part.shown)

-- A motion-only frame must animate detached fragments without resubmitting
-- settled sites, then sweep the last fragments when there is no material tick.
s=A.restoreState(snapshot,2)
local plan={}
local function planned(t,initial)
    if A.planWeatherRender(plan,s,A.runtime.edges,opt,t,t,0,1,initial,initial,false,false,false) then
        edge:draw(s,light,opt,t,false,true,plan)
    end
end
planned(0,true)
assert(part.shown)
local savedY=part.y
A.advanceMotion(s,.02)
planned(.02,false)
assert(not plan.frostShards and part.y==savedY)
A.advanceMotion(s,.05)
planned(.07,false)
assert(plan.frostShards and not plan.sites and part.y<savedY)
A.advanceMotion(s,2)
planned(2.07,false)
assert(plan.frostShards and not plan.sites and not part.shown)

local old=snapshot.sites.frost[slot]
old.shardAge,old.shardMass,old.regrowIn=0/0,2,math.huge
restored=A.restoreState(snapshot,2).sites.frost[slot]
assert(not restored.shardAge and not restored.regrowIn)
old.shardShape,old.shardAge,old.shardMass,old.nextShape,old.regrowIn=nil,nil,nil,nil,nil
old[1],old[2]=.44,123
restored=A.restoreState(snapshot,2).sites.frost[slot]
assert(restored.mass==.44 and restored.shape==123 and not restored.fractureIn and not restored.shardAge)
print("Seeded rime fractures, separate clocks, regrowth, clipping, substrate and mid-flight reload verified.")
