local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local A=C.load()
local s=A.newState(1701)
A.advance(s,720,"snow",1,1,0,true,-8)
A.restoreRunoff(s)
local edge=A.runtime.edges.player
local light,opts={},{effekt=3,reduced=false,blitz=false}
A.mixLight(light,720,true)

local function shown(family,i)
    local r=edge.pool[family] and edge.pool[family][i]
    return r and r.shown and r
end
local function draw() edge:draw(s,light,opts,0,false) end
for i=1,A.slots do s.sites.snow[i].mass=.86 end
draw()
for i=1,2 do
    local outside=assert(shown("rimSnow",i),"both the portrait and the plate need a side deposit")
    local front=assert(shown("rimFold",i),"the side continues across the supported bezel")
    local rail=edge.snowRim[i]
    assert((i==1 and outside.nx<-.65) or (i==2 and outside.nx>.65))
    assert(outside.h<outside.w*.5 and front.asset==outside.asset)
    assert(front.owner==edge.contactFrame and front.t.masks[1]==edge.contactMask)
    assert(edge.contactFrame:IsVisible())
    assert((front.x-rail.x)*rail.nx+(front.y-rail.y)*rail.ny-front.h*.5<0)
    assert(shown("shoulderSnow",i),"upper bend must continue the side deposit")
end
assert(shown("rimSnow",3) and shown("rimSnow",4),"snow hangs over both lower returns")
local prior=edge.pool.rimSnow[2]
local oldY,oldX=prior.y,prior.x
local writes=0
local set=prior.t.SetTexture
function prior.t:SetTexture(path) writes=writes+1; set(self,path) end
draw()
assert(writes==0 and edge.pool.rimSnow[2]==prior)
s.sites.snow[2].shedRemaining=1.5
draw()
assert(shown("rimSnow",2) and prior.y<oldY and prior.x==oldX and prior.asset:match("^Fracture"))
assert(not shown("rimFold",2),"a released patch has left its contact")
opts.reduced=true
draw()
assert(prior.y==oldY and prior.asset:match("^Snow") and shown("rimFold",2))
s.surfaceC,s.melt=6,.2
draw()
assert(prior.asset:match("^Thaw") and edge.pool.rimFold[2].asset==prior.asset)

-- A wipe on the outer face consumes its own site's local mass. The matching
-- fold and shoulder retire on the next pass while the opposite side survives.
local tx,ty=prior.ny*prior.w, -prior.nx*prior.w
local bx,by=prior.x-prior.nx*prior.h*.27,prior.y-prior.ny*prior.h*.27
assert(edge:brush(s,nil,bx-tx,by-ty,bx+tx,by+ty,1,true,0))
draw()
assert(not shown("rimSnow",2) and not shown("rimFold",2) and not shown("shoulderSnow",2))
assert(shown("rimSnow",1) and s.sites.snow[2].mass==.86)
for i=1,A.slots do s.sites.snow[i].mass=0 end
draw()
assert(not edge.contactFrame:IsShown() and not shown("rimSnow",1))
s.surfaceC,s.melt=-8,0
s.sites.frost[1].mass,s.sites.frost[2].mass=.67,.52
draw()
assert(shown("rimRime",1).asset:match("^Cold") and shown("rimRime",2).asset:match("^Cold"))
assert(shown("rimRimeFold",1) and not shown("rimSnow",2))
print("Palette snow follows both flanks, both lower returns, gravity, thaw, masks and local wipes.")
