local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{endcaps=false,paging=false,rows=2,x=520,y=100}
local A=C.load()
local R=A.runtime
local function visible(edge,family)
    local result={}
    for i,r in pairs(edge.pool[family] or {}) do if r.shown then result[i]=r end end
    return result
end
local function anchor(sprite)
    return sprite.x-sprite.nx*sprite.h/2,sprite.y-sprite.ny*sprite.h/2
end
C.command("kanten"); C.run(7)
local action=R.edges.actionbar
assert(next(visible(action,"hoar")),"clear cold air must grow dry frost at a measured corner")
assert(not next(visible(action,"sliding")) and not next(visible(action,"basin")))
C.run(18)
local circle=dofile("tests/contour_reference_fixture.lua")(A)
local function drawCircle() circle:draw(R.sim,R.light,SkycoatDB,R.play,false) end
drawCircle()
assert(next(visible(circle,"cornice")),"the curved shoulder needs a load-bearing bank")
local previous={}
local curved=false
for t=1,130 do
    C.advance(.05)
    drawCircle()
    for i,r in pairs(visible(circle,"sliding")) do
        local last=previous[r.token]
        if last and r.y<last.y-.005 and math.abs(last.nx-r.nx)>.0001 then curved=true end
        previous[r.token]={x=r.x,y=r.y,nx=r.nx}
        assert(A.edgeClear(circle.geom,r.x,r.y,r.nx,r.ny,r.w/2,r.h/2))
    end
end
assert(curved,"a visible clump must change both height and tangent along the curved border")
C.command("test tag regen stark"); C.command("temperatur mild"); C.run(19)
local basins=visible(action,"basin")
local id,pool=next(basins)
assert(pool and pool.asset:match("^FlowPuddle"),"runoff must feed a visible low corner")
local x,y=anchor(pool)
local wetRow
for i,site in ipairs(R.sim.sites.wet) do
    if site.mass>.4 then wetRow=i; break end
end
assert(wetRow,"no wet painted bezel to follow through freezing")
local inner=R.surfaces.tracker.wet[wetRow]
local originalX,originalY=inner.x,inner.y
C.command("wetter klar"); C.command("temperatur kalt")
local front=false
for i=1,380 do
    C.advance(.05)
    for _,family in ipairs({"basin","glaze"}) do
        local stage=visible(action,family)[id]
        if stage and stage.asset:match("^FlowFreeze") then front=true end
    end
end
assert(front,"partly frozen puddles must show a moving crystal front")
local lens=assert(visible(action,"glaze")[id],"the same receiving corner must turn to ice")
local xx,yy=anchor(lens)
assert(lens.asset:match("^FlowLens") and math.abs(x-xx)<.025 and math.abs(y-yy)<.025)
local glass=R.surfaces.tracker.glaze and R.surfaces.tracker.glaze[wetRow]
assert(glass and glass.alpha>.01 and glass.x==originalX and glass.y==originalY,"ice must stay on the original wet metal")
local shape=lens.asset
C.command("modul aktionsleiste aus"); C.command("modul aktionsleiste an")
assert(visible(action,"glaze")[id].asset==shape)
C.command("bewegung weniger"); drawCircle()
assert(not next(visible(circle,"sliding")) and not next(visible(action,"runnel")))
C.command("temperatur mild"); C.run(6)
assert(visible(action,"basin")[id],"thaw must re-wet the same corner")
print("Visible corner hoar, sliding snow on a curved border, in-place glazing, reduced motion and module rebind passed")
