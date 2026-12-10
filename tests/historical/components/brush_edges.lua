local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=dofile("tests/historical/contour_fixture.lua")(C)

-- A swept segment can enter and leave a thin, rotated sprite between polls.
-- Its axis-aligned bounding box alone would also catch the two empty corners.
local diag=math.sqrt(.5)
assert(A.brushHit,"a sweep needs to intersect the actual oriented footprint")
assert(math.abs(A.brushHit(-10,0,10,0,0,0,0,1,6,2)-.35)<.00001)
assert(A.brushHit(-1,-1,1,1,0,0,diag,diag,12,2))
assert(not A.brushHit(3,3,4,4,0,0,diag,diag,12,2))
assert(A.brushHit(0,0,0,0,0,0,0,1,6,2)==0)
assert(not A.brushHit(4,0,4,0,0,0,0,1,6,2))

local s=A.newState(1729)
A.restoreRunoff(s,nil)
local l,db={}, {effekt=3,reduced=false,blitz=false}
A.mixLight(l,720,true)
local edges=bar.contours(A)
local ring=dofile("tests/historical/minimap_fixture.lua")(A)
local function draw(e,t) e:draw(s,l,db,t or 0,false) end
local function shown(e,family,i)
    local r=e.pool[family] and e.pool[family][i or 1]
    return r and r.shown and r
end
local function sweep(e,r,height,t,reverse,halfSpan)
    local d=((height or .22)-.5)*r.h
    local x,y=r.x+d*r.nx,r.y+d*r.ny
    local tx,ty=r.ny*r.w*(halfSpan or .47),-r.nx*r.w*(halfSpan or .47)
    if reverse then tx,ty=-tx,-ty end
    return e:brush(s,nil,x-tx,y-ty,x+tx,y+ty,1,db.reduced,t or 0)
end
local function spray(e,path)
    local n,x,y=0,0,0
    for _,r in pairs(e.pool.brushSpray or {}) do
        if r.shown and (not path or r.asset:match(path)) then
            n=n+1; x=x+r.x; y=y+r.y
            assert(A.edgeClear(e.geom,r.x,r.y,r.nx,r.ny,r.w/2,r.h/2))
        end
    end
    if n>0 then return n,x/n,y/n end
    return 0
end

local action=edges.actionbar
draw(action)
assert(action.brush,"exposed material must respond to a sweep")
assert(not action:brush(s,nil,-90,0,90,0,1,false,0),"buttons and empty chrome are inert")
s.sites.snow[1].mass=.87
draw(action)
local bank=assert(shown(action,"bank"))
assert(not sweep(action,bank,.99),"the transparent sky above this bank must stay empty")
assert(sweep(action,bank))
draw(action,.04)
assert(not shown(action,"bank") and s.sites.snow[1].mass==.87,"only the touched module loses its dusting")
assert(spray(action,"^OverFlake")>=2,"loosened snow must scatter visible separate flakes")
assert(action:brushAnimating(.9),"an expired spray still needs a final clearing draw")
draw(action,.9)
assert(spray(action)==0 and not action:brushAnimating(.9))

-- A single actual shoulder or receiving pocket is independent on each module.
for _,key in ipairs({"minimap","tracker","target","actionbar"}) do
    local e=key=="minimap" and ring or edges[key]
    local corners=s.runoff[key]
    corners[1].bank,corners[2].bank=.17,.17
    draw(e,1)
    local id=shown(e,"cornice",1) and 1 or 2
    local r=assert(shown(e,"cornice",id),"missing shoulder on "..key)
    assert(sweep(e,r,.19,1,false,.18) and corners[id].bank==0 and corners[3-id].bank==.17,"wrong shoulder on "..key)
    corners[3-id].bank=0
    e:clearBrush()
end
s.sites.snow[1].mass=0
local c=s.runoff.actionbar[1]
db.reduced=true
for _,row in ipairs({{"toe","footSnow"},{"sandDrift","drift"},{"feed","feed"},{"basin","pool"}}) do
    c[row[2]]=.61; draw(action,2)
    assert(sweep(action,assert(shown(action,row[1])),.21,2),row[2])
    draw(action,2.1)
    if row[2]=="drift" then
        local moved=0; for _,m in ipairs(c.furrow.piles) do moved=moved+m end
        assert(moved>0 and c.drift==.61 and not s.runoff.actionbar[2].furrow)
        c.drift,c.furrow=0,nil
    else
        assert(c[row[2]]==0,row[2])
    end
    assert(spray(action)==0,"reduced motion quietly displaces "..row[2])
end
c.glaze=.65
s.sites.wet[2].ice=.63
draw(action,3)
local glaze=assert(shown(action,"glaze"))
assert(not sweep(action,glaze,.21,3) and c.glaze==.65)
assert(not sweep(action,assert(shown(action,"water",2)),.47,3),"a frozen bead cannot splash")
c.glaze,s.sites.wet[2].ice=0,0

c.pool=.6
draw(action,4)
local pool=assert(shown(action,"basin"))
local ax,ay=action.geom.anchor:GetCenter()
MainStatusTrackingBarContainer=C.native(UIParent,"Frame",ax+pool.x,ay+pool.y,pool.w+6,pool.h+6)
assert(not sweep(action,pool,.19,4) and c.pool==.6,"a newly visible native bar covers the old pool before rebind")
MainStatusTrackingBarContainer.visible=false
action.geom.owner.visible=false
assert(not sweep(action,pool,.19,4) and c.pool==.6,"a hidden native owner may still have yesterday's quads")
action.geom.owner.visible=true
c.pool=0

db.reduced=false
local parcel={p=.12,snow=.25,water=.40,ice=0,serial=713,shape=3511}
c.packets[1]=parcel
draw(action,5)
local moving=assert(shown(action,"runnel"))
local replacement={p=.13,snow=0,water=.3,ice=0,serial=714,shape=5891}
c.packets[1]=replacement
assert(not sweep(action,moving,.40,5) and replacement.water==.3,"an obsolete sprite slot must not steal a new parcel")
c.packets[2]=parcel
assert(sweep(action,moving,.39,5) and parcel.water==0 and replacement.water==.3)
c.packets={}
c.solidDrop=false; c.drop,c.dropP=.16,.3
draw(action,5.1)
assert(sweep(action,assert(shown(action,"overflow")),.59,5.1) and c.drop==0)
action:clearBrush()

for _,row in ipairs({{"fall","flakes","^OverFlake"},{"rain","incoming","^Over"},
                      {"blow","sand","^SandStrike"}}) do
    s[row[1]],s.flow=1,.37
    draw(action,6)
    local particle=assert(shown(action,row[2]))
    assert(sweep(action,particle,row[1]=="blow" and .17 or .5,6))
    draw(action,6.08)
    assert(not shown(action,row[2]) and spray(action,row[3])>=1,"swatted particle should fly out of its own slot")
    assert(action:brushAnimating(7))
    draw(action,7)
    assert(shown(action,row[2]) and not action:brushAnimating(7))
    s[row[1]]=0; action:clearBrush()
end

-- A genuine patch of film can be wiped locally from the front contact pass.
s.condensation=.86; db.reduced=true
for _,key in ipairs({"target","actionbar"}) do
    local e=edges[key]
    draw(e,8)
    local id,r
    for i,patch in pairs(e.pool.condensate) do if patch.shown then id,r=i,patch; break end end
    assert(r and sweep(e,r,.39,8) and A.brushedSite(s,key,"outer","condensation",id)==0
        and s.condensation==.86,"failed to wipe a bead from exposed metal on "..key)
    draw(e,8.15)
    assert(not shown(e,"condensate",id) and e.contactFrame.mouse==false and e.contactFrame.wheel==false)
end
db.reduced=false
local map=ring
s.condensation=0; s.fall=1
draw(map,9)
assert(not map:brush(s,nil,-10,0,10,0,1,false,9),"the map disk never engages a rim brush")
local falling=assert(shown(map,"flakes"))
assert(sweep(map,falling,.49,9))
for i=0,13 do
    draw(map,9+i*.035)
    for _,r in pairs(map.pool.brushSpray or {}) do
        if r.shown then
            local dy=r.y+.012*map.geom.height
            local distance=math.sqrt(r.x*r.x+dy*dy)-map.geom.width*.456
            local radius=math.sqrt(r.w*r.w+r.h*r.h)*.5
            assert(distance-radius>=-.001 and distance+radius<=map.profile.reach+.001,"spray must stay in the exposed map band")
        end
    end
end
map:hide()
assert(not sweep(map,falling,.49,9.5) and not map:brushAnimating(9.5))

-- Measure the splash on a straight top rail so outward is screen-up.
local rail=action.geom.rim.top
action:clearBrush()
action:brushBurst("water",0,rail+1,0,1,-17,0,.60,false,11)
draw(action,11)
local _,_,startY=spray(action)
draw(action,11.15)
local _,midX,midY=spray(action)
draw(action,11.28)
local _,endX,endY=spray(action)
assert(midX< -2 and endX<midX and midY>startY+2 and endY<midY-1,"beads follow the swipe through a short splash arc")

for _,direction in ipairs({-1,1}) do
    action:clearBrush()
    action:brushBurst("sand",0,rail+1,0,1,17*direction,0,.6,false,12)
    draw(action,12.19)
    local n,x,y=spray(action,"^SandStrike")
    assert(n>=3 and x*direction>math.abs(y-rail),"sand grains travel sideways in the cursor direction")
end
for i=1,28 do
    action:brushBurst("snow",0,rail+1,0,1,10,0,.76,false,14)
    draw(action,14)
end
local allocated=#action.frame.textures
for i=1,35 do
    action:brushBurst("sand",0,rail+1,0,1,-10,0,.79,false,14.01)
    draw(action,14.01)
end
assert(#action.frame.textures==allocated and spray(action)>0,"continuous brushing must reuse the particle textures")

local function replay(seed)
    s=A.newState(seed)
    draw(action,0)
    action:brushBurst("snow",0,rail+1,0,1,18,0,.8,false,0)
    draw(action,.12)
    local positions={}
    for _,r in ipairs(action.pool.brushSpray) do
        if r.shown then positions[#positions+1]=string.format("%s %.7f %.7f %.7f",r.asset,r.x,r.y,r.w) end
    end
    assert(#positions>=3)
    return table.concat(positions," ")
end
local first=replay(2459)
assert(replay(2459)==first,"restarting the same seeded scene and stroke must reproduce its powder")
assert(replay(3203)~=first,"a different weather seed must give different airborne flakes")

local function twoPatches(order)
    s=A.newState(2459)
    local edge=A.newOverhang("actionbar")
    edge:bind(action.geom)
    -- Previous weather can allocate these two pooled textures in either order.
    for _,i in ipairs(order) do
        s.sites.snow[i].mass=1; draw(edge)
        s.sites.snow[i].mass=0
    end
    s.sites.snow[2].mass,s.sites.snow[3].mass=1,1
    draw(edge)
    assert(edge:brush(s,nil,-145,rail+.8,30,rail+.8,1,false,0))
    draw(edge,.06)
    local positions={}
    for _,r in ipairs(edge.pool.brushSpray) do
        if r.shown then positions[#positions+1]=string.format("%.7f %.7f %.7f",r.x,r.y,r.w) end
    end
    assert(#positions>=6 and A.brushedSite(s,"actionbar","outer","snow",2)==0
        and A.brushedSite(s,"actionbar","outer","snow",3)==0)
    return table.concat(positions," ")
end
assert(twoPatches({2,3})==twoPatches({3,2}),"replayed spray must be independent of pooled texture allocation order")
print("Circular and straight rims, swept ink, local deposits and parcels, particle swats and clipped feedback verified")
