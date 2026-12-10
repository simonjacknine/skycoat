-- Isolated component fixture for the contour renderer's circular geometry.
-- This renderer is drawn by the test and never registered as a weather target.
return function(A,edge,surface)
    local ui=A.inspectUI()
    local host,art,arcs,clip=A.findSurface("minimap",ui)
    assert(art,"expected a measured circular border")
    local geom=assert(A.resolveEdges("minimap",host,art,clip.open,ui))
    edge=edge or A.newOverhang("minimap")
    edge:bind(geom)
    assert(edge.active)
    if surface then assert(surface:bind(host,art,arcs,clip)) end
    return edge,surface
end
