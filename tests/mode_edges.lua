local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bars=dofile("tests/action_fixture.lua")(C)
bars.layout{x=540,y=90,rows=2,endcaps=true,paging=false}
local A=C.load()
local R=A.runtime
local seed=1
while A.demoChapter(0,seed)~="Winter" do seed=seed+1 end
C.command("seed "..seed)
C.command("effect 3")
C.command("demo")
C.run(15,20)
for _,key in ipairs(C.nativeModuleKeys) do
    local e=R.edges[key]
    local crossed=false
    for i,face in pairs(e.pool.snowFront or {}) do
        local bank=e.pool.bank[i]
        if face.shown and bank.shown then
            local depth=(bank.x-face.x)*bank.nx+(bank.y-face.y)*bank.ny+(face.h-bank.h)*.5
            assert(A.edgeClear(e.geom,face.x,face.y,face.nx,face.ny,face.w/2,face.h/2,true))
            if key=="tracker" or key=="minimap" then assert(face.t.masks[2]==e.contactCutout) end
            crossed=crossed or depth>.1
        end
    end
    assert(crossed and e.contactFrame:IsVisible(),key.." demo snow did not cross the decorative rim")
end
-- Exercise the public commands. All sources publish their actual scene to
-- the same visible edge and native-surface renderers with the chosen profile.
local edge,surface=R.edges.tracker,R.surfaces.tracker
for _,command in ipairs({"live","test noon rain heavy","extended","edges","loop","thaw","forge","climate-tour","sandstorm","material","demo"}) do
    C.command(command)
    C.run(.6,20)
    local current=R.mode=="live" and R.real or R.sim
    assert(edge.drawnState==current and surface.drawnState==current and edge.effectTier==3,command)
end
print("Live weather and all preview commands use the same renderers; winter journey coats the exposed native edges.")
