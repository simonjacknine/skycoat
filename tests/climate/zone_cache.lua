local C=dofile("tests/client.lua")
local current,zone=42,"Winter"
local reads=0
local metadata={[42]={mapID=42,mapType=3,name=zone}}
C_Map={GetBestMapForUnit=function() return current end,GetMapInfo=function(id)
    reads=reads+1
    return metadata[id]
end}
GetZoneText=function() return zone end
local A=C.load()
local profile={humidity=.7,sand=.1}
A.climateCatalog={maps={[42]=-10},ambientByMap={[42]=profile}}
local function verify(place)
    local t,p,source,ambient=A.readZoneClimate()
    assert(t==-10 and p==place and source=="map" and ambient==profile)
end
verify("Winter")
local before=reads
for i=1,40 do verify("Winter") end
assert(reads==before,"stationary climate repeatedly queried map metadata: "..(reads-before))
for _,event in ipairs({"ZONE_CHANGED","ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA","PLAYER_ENTERING_WORLD"}) do
    metadata[42].name=event
    C.event(event)
    assert(A.runtime.live.place==event,"stale map result after "..event)
end
current=nil
zone="Nowhere"
local t,p=A.readZoneClimate()
assert(not t and p==zone)
print("Stable climate hits keep the full tuple and each world/zone signal refreshes metadata.")
