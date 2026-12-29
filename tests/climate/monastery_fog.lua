-- All four classic wings share map 189. Do not rely on a zone-change
-- notification for a newly available (or no longer available) wing signal.
local A = {}
for _, name in ipairs({"Core/Live", "Climate/ClimateCatalog", "Climate/ZoneClimate"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat", A)
end
local id, name, sub, mini, dungeon = 189, "Scarlet Monastery"
function IsInInstance() return true, "party" end
function GetInstanceInfo() return name, "party", 1, "", 5, 0, false, id, 5, dungeon end
function GetSubZoneText() return sub end
function GetMinimapZoneText() return mini end

local function check(fog)
    local temp, place, _, profile = A.readZoneClimate(nil, true)
    assert(temp==14 and profile.humidity==.61 and profile.sand==0)
    assert(profile.fog==fog and profile.indoorFog==(fog and true), tostring(place).." / "..tostring(sub))
end
check(nil)
for _, s in ipairs({"Friedhof","Graveyard","Scarlet Monastery: Graveyard","Scharlachrotes Kloster (Friedhof)"}) do
    sub=s
    check(.50)
end
mini="Graveyard"
for _, s in ipairs({"Bibliothek","Cathedral","Waffenkammer","Other Graveyard"}) do
    sub=s
    check(nil)
end
sub=nil
check(.50)
mini=nil
function GetZoneText() return "Scharlachrotes Kloster - Friedhof" end
check(.50)
GetZoneText=nil
check(nil)
dungeon=18
check(.50)
for _, d in ipairs({163,164,165}) do
    dungeon=d
    check(nil)
end
dungeon=nil
local x,y,map
function UnitPosition(unit) assert(unit=="player"); return x,y,18,map end
x,y,map=1689,1053,189
check(.50)
x,y=1053,1689
check(.50)
x,y=1820,1416
check(.50)
for _, point in ipairs({{856,1321},{1202,1399},{1611,-323},{255,-209},{0,0}}) do
    x,y=unpack(point)
    check(nil)
end
x,y,map=1689,1053,0
check(nil)
function issecretvalue(value) return value==x end
map=189
check(nil)
issecretvalue=nil
function UnitPosition() error("unavailable") end
check(nil)
id,name=nil,"Scarlet Monastery - Graveyard"
check(.50)
sub="Bibliothek"
check(nil)
sub,name=nil,"Scharlachrotes Kloster"
check(nil)
name=nil
function GetRealZoneText() return "Scarlet Monastery - Graveyard" end
check(.50)
GetRealZoneText=nil
id,name,sub=36,"The Deadmines","Friedhof"
assert(A.readZoneClimate(nil,true)==13 and select(4,A.readZoneClimate(nil,true)).fog==nil)
print("Scarlet Monastery fog is restricted to confirmed graveyard visits.")
