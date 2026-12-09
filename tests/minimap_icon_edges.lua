local C=dofile("tests/client.lua")
-- Actual Camelot texture tile (8026705), rather than the legacy 215x226
-- minimap in the generic client fixture. Each outer path should make contact
-- inside the measured bronze band, 96..104 units from the tile center.
local atlasInfo=C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo=function(name)
    if name:lower():find("minimap") then return {width=253,height=253} end
    return atlasInfo(name)
end
for _,art in ipairs({MinimapCompassTexture,MinimapCompassTextureUnderlay,MinimapBackdrop}) do
    art.w,art.h=253,253
end
local A=C.load()
C.command("symbol aus")
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
local edge=A.runtime.edges.minimap
local surface=A.runtime.surfaces.minimap
local cx,cy=Minimap:GetCenter()
local snow,light=A.newState(1729),{}
A.mixLight(light,720,true)
for i=1,200 do A.advance(snow,720,"snow",3,1,.1,true,-8) end
local options={effekt=2,reduced=false,blitz=false}
local function metal(x,y)
    local r=math.sqrt(x*x+y*y)
    assert(r>=96 and r<=104,"minimap contact is outside bronze, radius "..r)
end
local function checkRim()
    for _,s in ipairs(edge.geom.segments) do
        if s.r then
            metal(s.cx+s.r*math.cos(s.a),s.cy+s.r*math.sin(s.a))
            metal(s.cx+s.r*math.cos(s.b),s.cy+s.r*math.sin(s.b))
        end
    end
    assert(#edge.routes==2)
    for _,route in ipairs(edge.routes) do
        for i=0,10 do metal(A.runoffPoint(route,i/10)) end
        metal(route.pendantX,route.pendantY)
    end
    local mask=surface.cutout
    -- MapMask's opaque radial band sits at .456 of its own width, with
    -- its center .012 of its height below its local midpoint.
    assert(math.abs(mask.y-.012*mask.h)<.01)
    metal(mask.w*.456,0)
end
for _,suffix in ipairs({"","-c60"}) do
    MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"..suffix
    MinimapCompassTextureUnderlay.atlas="UI-HUD-Minimap-Frame-Circle"..suffix
    MinimapCompassTextureUnderlay.visible=true
    C.layout("EDIT_MODE_LAYOUTS_UPDATED")
    assert(edge.geom.rotating and surface.rotating)
    checkRim()
    MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame"..suffix
    MinimapCompassTextureUnderlay.visible=false
    C.layout("EDIT_MODE_LAYOUTS_UPDATED")
    assert(not edge.geom.rotating and not surface.rotating)
    checkRim()
end
surface:draw(snow,light,options,20,false)
local upper
for _,row in ipairs(surface.snow) do
    if row.alpha>0 and row.x>0 then upper=row; break end
end
assert(upper)
local depositX,depositY=upper.x,upper.y
metal(depositX,depositY)
local button=C.native(Minimap,"Button",cx+depositX,cy+depositY,28,28)
button.icon=C.native(button,"Texture",button.x,button.y,24,24)
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
surface:draw(snow,light,options,20,false)
assert(upper.alpha==0 and surface.openArcs~=surface.localArcs)
-- Move within the same quadrant. The old patch must reappear at its exact
-- deposited position and every native route must retain its identity.
local unchangedArcs,unchangedLocalArcs=surface.openArcs,surface.localArcs
local host,art,arcs,clip=A.findSurface("minimap")
assert(surface:bind(host,art,arcs,clip) and surface.drawnState==snow,
    "equivalent clipping rectangles must preserve the rendered state")
local arc=depositX>60 and 73 or 15
button.x,button.y=cx+100*math.cos(math.rad(arc)),cy+100*math.sin(math.rad(arc))
host,art,arcs,clip=A.findSurface("minimap")
assert(arcs==unchangedArcs and clip.open==unchangedLocalArcs)
assert(surface:bind(host,art,arcs,clip) and surface.drawnState==nil,
    "moving the clipping rectangle within an arc must invalidate the rendered state")
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
surface:draw(snow,light,options,20,false)
assert(upper.alpha>0 and upper.x==depositX and upper.y==depositY and #edge.routes==2)
for _,q in ipairs(surface.snow) do
    if q.alpha>0 then
        assert(A.edgeClear(surface.clip,q.x,q.y,-math.sin(q.angle),math.cos(q.angle),q.size/2,q.size/2))
    end
end
for _,t in ipairs(surface.textures) do assert(#t.masks<=3) end
local route=edge.routes[1]
local x,y=A.runoffPoint(route,1)
button.x,button.y=cx+x,cy+y
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
route=edge.routes[1]
assert(#edge.routes==2 and route.pendantScale and math.abs(route.pendantX-x)<.01 and route.pendantY<y-14)
local corner=snow.runoff.minimap[route.id]
corner.icicle=.04
edge:draw(snow,light,options,20,false)
local pendant=edge.pool.icicle[route.id]
assert(pendant.shown and edge:clearQuad(pendant.x,pendant.y,pendant.nx,pendant.ny,pendant.w,pendant.h))
for _,delta in ipairs({3,6}) do
    button.x=cx+x+delta
    C.layout("EDIT_MODE_LAYOUTS_UPDATED")
    edge:draw(snow,light,options,20,false)
    assert(pendant.shown and math.abs(edge.routes[1].pendantX-x-delta)<.01)
end
print("Moving minimap buttons preserve local deposits, open sectors and attached icicles")
