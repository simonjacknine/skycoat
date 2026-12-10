local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local function unexpected()
    error("weather inspected minimap controls")
end
local map=Minimap
local button=C.native(map,"Button",300,334,30,30)
button.IsForbidden,button.GetRect=unexpected,unexpected
map.GetChildren,MinimapBackdrop.GetChildren=unexpected,unexpected
for _,visible in ipairs({true,false,true}) do
    button.visible=visible
    button.x=button.x+10
    local host,art,arcs=A.findSurface("minimap",{})
    assert(art and arcs==15,"button discovery changed the native surface")
    local edge=assert(A.resolveEdges("minimap",host,art,arcs,{}),"button discovery changed the outer edge")
    assert(#edge.segments==4 and not edge.mapLips)
end
print("The native minimap binds without reading its buttons or child lists.")
