local C=dofile("tests/client.lua")
local current=1429
local zones={[1429]="Wald von Elwynn",[1455]="Eisenschmiede"}
C_Map={
    GetBestMapForUnit=function() return current end,
    GetMapInfo=function(id)
        if zones[id] then return {mapID=id,name=zones[id],mapType=3,parentMapID=1415} end
    end,
}
function GetRealZoneText() return zones[current] end
GetZoneText=GetRealZoneText
C.day=true; C.hour=12
local A=C.load()
local R=A.runtime
local function emissive(surface)
    local sum=0
    for _,t in ipairs(surface.frame.textures) do
        if t.shown and t.all and t.r>t.g*1.35 and t.g>t.b*1.5 then
            assert(t.masks[1]==surface.nativeMask and t.masks[2]==surface.cutout,
                "heat on a native surface needs both the art alpha and the content cutout")
            sum=sum+t.alpha
        end
    end
    return sum
end
-- Drive the surface renderer directly once to isolate the material mask/strength.
local dry=A.newState(71)
A.advance(dry,720,"clear",nil,1,1,true)
dry.glow=1
local ring=A.newSurface("minimap")
assert(ring:bind(A.findSurface("minimap")))
for _,surface in ipairs({ring,R.surfaces.tracker}) do
    local last=0
    for level=1,3 do
        surface:draw(dry,R.light,{effekt=level,reduced=true},0,false)
        local ink=emissive(surface)
        assert(ink>0 and (level==1 or ink==last),"masked metal must retain its heat brightness across profiles")
        last=ink
    end
    dry.glow=0
    surface:draw(dry,R.light,{effekt=2,reduced=false},0,false)
    assert(emissive(surface)==0,"cooling must clear the same masked textures")
    dry.glow=1
end
-- With no rain, wind, moon, snow or steam, the live scheduler must still draw
-- the heating transition, and then let a steady, warm daytime view rest.
C.run(6)
local metal=R.surfaces.tracker
assert(emissive(metal)==0)
current=1455; C.event("ZONE_CHANGED_INDOORS")
assert(emissive(metal)==0,"entering the forge with cool metal must not light it immediately")
C.run(18)
assert(R.real.surfaceC>37 and emissive(metal)>.06 and (R.real.steam or 0)==0,
    "clear dry live daylight must redraw the increasing heat independently of weather")
C.run(48)
local hot=emissive(metal)
local pass=R.edges.tracker.pass
C.run(2)
assert(emissive(metal)==hot and R.edges.tracker.pass<=pass+1,"steady dry heat must not animate continuously")
current=1429; C.event("ZONE_CHANGED_NEW_AREA")
assert(emissive(metal)>.06,"warmth must survive the zone event")
C.run(14)
assert(emissive(metal)==0,"idle live surfaces must redraw all the way back to cold")
print("Maskierte Metallglut, drei Effektstärken und der ruhende Live-Renderer beim Erwärmen und Abkühlen geprüft.")
