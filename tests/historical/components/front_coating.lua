local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local A=dofile("tests/historical/contour_fixture.lua")(C)
local state=A.newState(60432)
for i=1,900 do A.advance(state,720,"snow",3,1,.1,true,-12) end
local e=A.runtime.edges.target
local light,options={},{effekt=3,reduced=false,blitz=false}
A.mixLight(light,720,true)
local function draw() e:draw(state,light,options,0,false) end
local function check(family,source)
    local found=false
    for i,face in pairs(e.pool[family] or {}) do
        if face.shown then
            local base=assert(e.pool[source][i])
            assert(base.shown and face.owner==e.contactFrame and face.t.masks[1]==e.contactMask)
            if base.paletteGroup then
                assert(face.paletteGroup and face.paletteIndex==base.paletteIndex and face.paletteSeed==base.paletteSeed,
                    family.." selected different artwork from the material on the rim")
                if family=="snowFront" then
                    assert(face.paletteGroup.name=="SnowLip" and face.paletteMask)
                    assert(base.paletteGroup.name=="OverBank" and base.paletteMask)
                end
            end
            local inward=(base.x-face.x)*base.nx+(base.y-face.y)*base.ny+(face.h-base.h)*.5
            assert(inward>0 and A.edgeClear(e.geom,face.x,face.y,face.nx,face.ny,face.w/2,face.h/2,true))
            found=true
        end
    end
    assert(found,family)
end
draw()
assert(e.contactFrame:IsVisible() and not e.contactFrame.mouse and not e.contactFrame.wheel)
check("snowFront","bank")
-- Exercise the curved portrait artwork separately from the active target bezel.
local portrait=A.newOverhang("player")
assert(portrait:bind(A.resolveEdges("player")))
portrait:draw(state,light,options,0,false)
local front=portrait.pool.snowFront
local gold=false
for _,face in pairs(front) do
    if face.shown and math.abs(face.nx)>.1 then gold=true end
end
assert(gold,"the painted shoulder must continue onto the curved bezel")
for _,site in ipairs(state.sites.wet) do site.mass,site.ice=.55,0 end
for _,site in ipairs(state.sites.dust) do site.mass=.65 end
state.wet,state.dust=.55,.65
draw()
check("dustFront","silt")
check("waterFront","water")
check("rimeFront","ice")
local original=e.geom
local g={}
for k,v in pairs(original) do g[k]=v end
g.blocks={unpack(g.blocks)}
g.blocks[#g.blocks+1]={left=-180,right=180,bottom=-160,top=160}
assert(e:bind(g))
draw()
assert(not e.contactFrame:IsShown(),"no foreground may survive complete occlusion")
assert(e:bind(original))
C.combat=true
draw()
assert(not e.contactFrame:IsShown(),"a stale atlas mask cannot be reused after a combat layout change")
C.combat=false
draw()
check("snowFront","bank")
print("Coatings follow visible deposits onto masked metal and recover after occlusion and combat.")
