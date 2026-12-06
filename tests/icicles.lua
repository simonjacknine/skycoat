local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local s=A.newState(1701)
A.advance(s,720,"clear",nil,1,0,true)
A.restoreRunoff(s)
local c=s.runoff.actionbar[1]
local function tick(n)
    for i=1,n do A.advanceRunoff(s,.05,0) end
end
s.surfaceC,s.cold=-12,1
tick(50)
assert(c.icicle==0 and c.tipWater==0,"dry cold must leave the underside bare")
c.pool=.12
tick(20)
assert(c.glaze>0 and c.icicle==0,"standing water can freeze without a hanging drop")
c.pool,c.glaze,c.outlet=0,0,.052
tick(50)
local first=c.icicle
assert(first>.005 and c.outlet>0 and math.abs(first+c.outlet-.052)<1e-9 and c.glaze==0,
    "only water at the outlet must feed the separate pendant ice")
local light,opts={}, {effekt=3,reduced=false,blitz=false}
A.mixLight(light,720,true)
local edge=A.runtime.edges.actionbar
local function draw() edge:draw(s,light,opts,0,false) end
local function sprite(family)
    local q=edge.pool[family] and edge.pool[family][1]
    if q and q.shown and q.pass==edge.pass then return q end
end
local bare=A.restoreState(A.saveState(s),99)
bare.runoff.actionbar[1].icicle=0
edge:draw(bare,light,opts,0,false)
local source=assert(sprite("lipWater"),"the outlet must visibly hold its water before freezing")
assert(A.displace(bare,"actionbar","outer","outlet",1,1)=="water")
edge:draw(bare,light,opts,0,false)
assert(not sprite("lipWater") and not sprite("icicle"))
draw()
local small=assert(sprite("icicle")).h
c.outlet=c.outlet+.03
tick(60); draw()
local q=assert(sprite("icicle"))
local lipX,lipY=A.runoffPoint(edge.routes[1],1)
assert(q.h>small and q.ny==-1 and q.nx==0 and q.y<lipY and q.y-q.h*.5>=lipY-22)
local ice=c.icicle
local stored=A.saveState(s)
local clone=A.restoreState(stored,99).runoff.actionbar[1]
assert(clone.icicle==ice and clone.outlet==c.outlet)
stored.runoff.actionbar[1].icicle=0/0
stored.runoff.actionbar[1].tipWater=-1
local invalid=A.restoreState(stored,99).runoff.actionbar[1]
assert(invalid.icicle==0 and invalid.tipWater==0)
s.surfaceC,s.cold=42,0
tick(1); draw()
local bead=assert(sprite("icicleTip"),"the first warm step must leave a bead on the tip")
assert(c.icicle<ice and c.tipWater>0 and not c.tipSteam and not sprite("icicleSteam"))
q=assert(sprite("icicle"))
assert(bead.x==q.x and bead.y<q.y and bead.y-bead.h*.5>=lipY-22)
local drop,plume
for i=1,130 do
    tick(1); draw()
    if c.tipOrigin and c.drop>0 then
        local d=assert(sprite("overflow"))
        assert(not c.solidDrop and d.x==lipX and d.y-d.h*.5>=lipY-22.0001)
        drop=true
    end
    if sprite("icicleSteam") and sprite("icicle") then plume=true end
end
assert(drop and plume,"hot ice must release local vapor and real falling meltwater")
opts.reduced=true; draw()
assert(not sprite("overflow"))
print("Eiszapfen aus überschüssigem Wasser, Spitzentropfen, lokaler Dampf und Schwerkraft geprüft.")
