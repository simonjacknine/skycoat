local C=dofile("tests/client.lua")
local map,inside,sub=1459,false,""
local zone="Ironforge"
function IsIndoors() return inside end
function IsInInstance() return inside,inside and "pvp" or "none" end
function GetInstanceInfo()
    if inside then return "Alterac Valley","pvp",0,"",5,0,false,30 end
    return "World","none",0,"",5,0,false,0
end
function GetZoneText() return zone end
GetRealZoneText=GetZoneText
function GetSubZoneText() return sub end
function GetMinimapZoneText() return "Icewing Pass" end
C_Map={
    GetBestMapForUnit=function() return map end,
    GetMapInfo=function(id)
        if id==1459 then return {name="Alterac Valley",mapID=id,mapType=3} end
        if id==9000 then return {name="Old floor",mapID=id,mapType=5,parentMapID=1459} end
    end,
}
local A=C.load()
local l=A.runtime.live
assert(l.thermal==42 and l.place=="Ironforge","a stale battleground map overrode the city")
map=9000
C.event("ZONE_CHANGED_NEW_AREA")
assert(l.thermal==42 and l.place=="Ironforge","a stale parent overrode the city")
zone,inside="Alterac Valley",true
for _,name in ipairs({"","Alterac Valley","Icewing Pass"}) do
    sub=name
    C.event("ZONE_CHANGED_INDOORS")
    assert(l.thermal==-14 and l.place=="Icewing Pass" and l.climateSource=="shelter",name)
end
sub="Icewing Bunker"
C.event("ZONE_CHANGED_INDOORS")
assert(l.thermal==20 and l.climateSource=="instance","stale minimap overrode a specific subzone")
print("Battleground climate respects the instance gate and specific covered sites.")
