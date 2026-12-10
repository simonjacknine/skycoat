local C=dofile("tests/client.lua")
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{count=3,horizontal=false,rows=2,endcaps=false,paging=false}
local A=dofile("tests/historical/contour_fixture.lua")(C)
local s=A.newState(60432)
local function advance(kind,temp,count)
    for i=1,count do A.advance(s,720,kind,3,1,.1,true,temp) end
end
advance("clear",-12,800)
assert(s.snowPack==0,"dry cold cannot age absent snow")
advance("snow",-12,40)
local fresh=s.snowPack
advance("snow",-12,1200)
assert(fresh<.1 and s.snowPack==1)
local saved=A.saveState(s)
assert(A.restoreState(saved,23).snowPack==1)
saved.snowPack=nil
assert(A.restoreState(saved,23).snowPack==0,"pre-existing saves begin with fresh cover")
saved.snowPack=0/0
assert(A.restoreState(saved,23).snowPack==0)

local edge=bar.contour(A)
local light,opts={}, {effekt=3,reduced=false,blitz=false}
A.mixLight(light,720,true)
local function draw() edge:draw(s,light,opts,0,false) end
local function shown(family,i)
    local q=edge.pool[family] and edge.pool[family][i]
    return q and q.shown and q
end
local c=s.runoff.actionbar[2]
c.icicle,c.tipWater,c.dropP,c.drop,c.iceDrop=.18,0,1,0,nil
s.snowPack=0
draw()
local small=assert(shown("icicle",2)).h
local w=shown("icicle",2).w
s.snowPack=1
for _,site in ipairs(s.sites.snow) do site.mass,site.shedRemaining=.85,nil end
draw()
local attached=assert(shown("icicle",2))
assert(attached.h>small*1.7 and attached.w==w)
local h,y=attached.h,attached.y
assert(shown("rimSnow",1) and shown("rimSnow",2),"side and lower ledge must both carry snow")
for i=1,2 do
    local base=shown("rimSnow",i)
    assert(base.paletteGroup.name=="OverBank" and base.paletteSeed==s.sites.snow[i].shape)
    local face=shown("rimSnowFront",i)
    if face then assert(face.paletteGroup.name=="SnowLip" and face.paletteIndex==base.paletteIndex and face.paletteMask) end
end
local sideY=shown("rimSnow",1).y
s.sites.snow[1].shedRemaining=1
draw()
assert(shown("rimSnow",1).y<sideY)
opts.reduced=true
draw()
assert(shown("rimSnow",1).y==sideY)
opts.reduced=false

-- Frozen shape and fall depth follow the fracture, including through a reload.
c.fractureMass=.17
A.advanceRunoff(s,.05,0)
assert(c.iceDrop and c.dropPack==1)
s=A.restoreState(A.saveState(s),23)
c=s.runoff.actionbar[2]
assert(c.dropPack==1 and c.iceDrop)
s.snowPack=0
draw()
local shard=assert(shown("fallingIce",2))
assert(math.abs(shard.h-h)<.05 and math.abs(shard.y-y)<.05)
c.dropP=.8
draw()
assert(shown("fallingIce",2).y<y-16 and shard.w==w)
opts.reduced=true
draw()
assert(not shown("fallingIce",2))
-- A label partway down the new fall corridor shortens the whole trip.
local original=edge.geom
local g={}
for key,value in pairs(original) do g[key]=value end
g.blocks={unpack(original.blocks)}
local route=edge.routes[2]
local obstacleY=route.pendantY-38
g.blocks[#g.blocks+1]={left=route.pendantX-6,right=route.pendantX+6,bottom=obstacleY-1,top=obstacleY}
assert(edge:bind(g))
local limited=edge.routes[2]
assert(limited.pendantDepth<=38 and limited.pendantDepth>37)
opts.reduced=false
for _,phase in ipairs({0,.5,.95}) do
    c.dropP=phase
    draw()
    local ice=assert(shown("fallingIce",2))
    assert(ice.y-ice.h*.5>=obstacleY)
end
s.snowPack=1
advance("indoors",24,600)
assert(s.snowPack<.01 and s.snow<.03)
print("Frozen cover, reload, side shedding, rigid fracture and thaw checked.")
