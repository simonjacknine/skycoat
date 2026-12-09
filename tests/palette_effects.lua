local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local catalog={}
local function sequence(kind)
    local list={}
    for i=1,3 do
        local id="Test"..kind..i
        list[i]={id=id,path="Palette\\"..kind.."\\"..id..".blp"}
    end
    return list
end
for _,kind in ipairs({"cold","snow","thaw","icicle","slide","arcSlide","fracture","drift","mist","wind","flake","heap","rimFrost","glaze"}) do
    catalog[kind]=sequence(kind)
end
-- The first authored icicle occupies only the top half of its common canvas.
local youngIce={2}
for row=2,15 do youngIce[#youngIce+1]=0x00018000 end
catalog.icicle[1].ink=youngIce
A.useDepositPalette(catalog)

local s=A.newState(1701)
A.advance(s,720,"snow",1,1,0,true,-10)
s.surfaceC,s.cold=-10,1
A.restoreRunoff(s)
local opts,light={effekt=2,reduced=false,blitz=false},{}
A.mixLight(light,720,true)
local edge=A.runtime.edges.actionbar
local function draw(e)
    (e or edge):draw(s,light,opts,0,false)
end
local function sprite(e,family,i)
    local q=e.pool[family] and e.pool[family][i or 1]
    return q and q.shown and q
end

local c=s.runoff.actionbar[1]
c.icicle=.05*c.fractureMass
c.tipWater=.002
draw()
local pendant=assert(sprite(edge,"icicle"))
assert(pendant.asset=="Testicicle1","the pendant must select artwork from its growth load")
assert(pendant.nx==0 and pendant.ny==1,"root at source top and tip pointing down")
local bead=assert(sprite(edge,"icicleTip"))
assert(math.abs(bead.y+.22*bead.h-pendant.y)<.00001,"meltwater must touch the young icicle's painted tip")
c.tipWater=0
c.icicle=.9*c.fractureMass
draw()
assert(pendant.asset=="Testicicle3")
local x,y,w,h=pendant.x,pendant.y,pendant.w,pendant.h
c.drop,c.icicle,c.iceDrop,c.solidDrop,c.dropP=c.icicle,0,true,true,0
draw()
local falling=assert(sprite(edge,"fallingIce"))
assert(falling.asset==pendant.asset and falling.w==w and falling.h==h and falling.y==y and falling.x==x)
assert(falling.ny==1 and not sprite(edge,"icicle"))
c.dropP=.6
draw()
assert(falling.y<y and falling.w==w and falling.h==h and falling.asset=="Testicicle3")
local savedY=falling.y
s=A.restoreState(A.saveState(s),99)
draw()
assert(falling.y==savedY and falling.asset=="Testicicle3")
opts.reduced=true
draw()
assert(not sprite(edge,"fallingIce"))
print("Pendant stages follow frozen load, detach upright and survive reload.")

-- Both banks have the same material load. The curved runoff route uses its
-- own slide artwork, while the two ends of either route hold distinct piles.
c=s.runoff.actionbar[1]
local map=A.runtime.edges.minimap
local round=s.runoff.minimap[1]
local function packet()
    return {p=.05,shape=331,serial=1,snow=.25,water=0,ice=0}
end
c.bank,c.footSnow,c.packets[1]=.19,.47,packet()
round.packets[1]=packet()
s.frost=.32
s.sites.frost[1].mass=.32
s.sites.wet[1].ice,s.sites.wet[1].mass=.4,.15
opts.reduced=false
draw()
draw(map)
assert(sprite(edge,"cornice").asset:match("^Testdrift"),"a bank must show a supported snow drift")
assert(sprite(edge,"toe").asset:match("^Testheap"),"settled snow belongs in the receiving pocket")
assert(sprite(edge,"hoar").asset:match("^TestrimFrost"))
assert(sprite(edge,"frozenBead").asset:match("^Testglaze"))
assert(sprite(edge,"sliding").asset=="Testslide1")
assert(sprite(map,"sliding").asset=="TestarcSlide1")
c.packets[1].p=.9
draw()
assert(sprite(edge,"sliding").asset=="Testslide3")
opts.reduced=true
draw()
assert(not sprite(edge,"sliding"))

-- The same saved site retains its crack stage when its remaining shed time
-- is restored. Reduced motion keeps the bank's ordinary stationary art.
local site=s.sites.snow[1]
site.mass,site.shape,site.shedRemaining=.72,731,.32
opts.reduced=false
draw()
assert(sprite(edge,"bank").asset=="Testfracture3")
s=A.restoreState(A.saveState(s),99)
draw()
assert(sprite(edge,"bank").asset=="Testfracture3")
opts.reduced=true
draw()
assert(sprite(edge,"bank").asset=="Testsnow3")
s.surfaceC,s.melt=4,.16
draw()
assert(sprite(edge,"cornice").asset:match("^Testthaw"))
assert(sprite(edge,"toe").asset:match("^Testthaw"))
assert(sprite(edge,"ice").asset:match("^Testthaw"))
local surface=A.runtime.surfaces.tracker
surface:draw(s,light,opts,0,false)
assert(surface.glaze[1].asset:match("^Testglaze"))
print("Runoff, frost rims, bonded glaze, and shedding use the right material and path.")

-- Airborne flakes hold a seeded design. Changing flow animates their flight
-- without rebinding a texture. Winter mist and gusts need cold, wet weather.
s.surfaceC,s.cold,s.melt,s.kind=-8,1,0,"snow"
s.fall,s.mist,s.wind,s.windX=.85,.4,.7,-.6
opts.reduced=false
draw()
surface:draw(s,light,opts,0,false)
local snowflake=assert(sprite(edge,"flakes"))
assert(snowflake.asset:match("^Testflake") and surface.flakes[1].asset:match("^Testflake"),
    "both snow particle renderers use a stable seeded flake")
local flakeAsset=snowflake.asset
assert(sprite(edge,"mist").asset=="Testmist2" and surface.haze[1].asset=="Testmist2")
s.mist=.9
draw()
surface:draw(s,light,opts,0,false)
assert(sprite(edge,"mist").asset=="Testmist3" and surface.haze[1].asset=="Testmist3",
    "thicker snow mist must advance both renderers to a denser plate")
assert(sprite(edge,"snowWind").asset:match("^Testwind"))
local writes=0
local setTexture=snowflake.t.SetTexture
function snowflake.t:SetTexture(path) writes=writes+1; setTexture(self,path) end
s.flow=s.flow+.03
draw()
assert(snowflake.asset==flakeAsset and writes==0)
opts.reduced=true
draw()
assert(not sprite(edge,"snowWind"))
local mist=sprite(edge,"mist")
local mx,my=mist.x,mist.y
s.flow=s.flow+1
draw()
assert(mist.x==mx and mist.y==my)
s.surfaceC,s.cold,s.kind,s.fall=20,0,"fog",0
opts.reduced=false
draw()
surface:draw(s,light,opts,0,false)
assert(sprite(edge,"mist").asset=="OverMist" and surface.haze[1].asset=="Haze")
assert(not sprite(edge,"flakes") and not sprite(edge,"snowWind"))
s.surfaceC,s.cold,s.kind,s.mist,s.snow=-10,1,"wind",0,0
draw()
assert(not sprite(edge,"snowWind") and not sprite(edge,"mist"))
s.kind,s.blow,s.mist,s.wind="sand",1,.7,.95
draw()
assert(sprite(edge,"mist").asset=="OverMist" and not sprite(edge,"snowWind"))
print("Airborne artwork follows actual snow and weather, with motion and texture reuse.")

-- An action-bar snow ledge reports its available outward depth, including
-- when the remaining snow is hot enough to release a plume.
s=A.newState(2718)
for i=1,160 do A.advance(s,720,"snow",2,1,.25,true,-12) end
local steam=false
for i=1,90 do
    A.advance(s,720,"clear",1,1,.25,true,42)
    draw()
    for _,q in pairs(edge.pool.snowSteam or {}) do
        if q.shown then
            assert(edge:clearQuad(q.x,q.y,q.nx,q.ny,q.w,q.h))
            steam=true
        end
    end
end
assert(steam,"snow heated on an exposed ledge must release local vapor")
print("Melting action-bar snow renders vapor on its measured ledge.")

-- A three-sequence pack from an older installation still uses native art
-- for effects that it did not supply.
A.useDepositPalette({cold=catalog.cold,snow=catalog.snow,thaw=catalog.thaw})
s=A.newState(1701)
A.advance(s,720,"snow",1,1,0,true,-8)
A.restoreRunoff(s)
s.surfaceC,s.cold,s.fall,s.mist,s.wind=-8,1,.85,.4,.7
c=s.runoff.actionbar[1]
c.icicle,c.bank,c.footSnow,c.packets[1]=.055,.3,.2,packet()
draw()
assert(sprite(edge,"icicle").asset:match("^Icicle[12]$") and sprite(edge,"icicle").ny==-1)
assert(sprite(edge,"sliding").asset:match("^FlowSlip"))
assert(sprite(edge,"cornice").asset:match("^Testsnow") and sprite(edge,"toe").asset:match("^Testsnow"))
assert(sprite(edge,"flakes").asset:match("^OverFlake") and sprite(edge,"mist").asset=="OverMist")
assert(not sprite(edge,"snowWind"))
print("Base-only packs retain existing weather and runoff artwork.")
