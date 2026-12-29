local A={}
assert(loadfile("Skycoat/Core/Live.lua"))("Skycoat",A)
local resolver,loadError=loadfile("Skycoat/Climate/ZoneClimate.lua")
assert(resolver,loadError)
resolver("Skycoat",A)

-- Only the game API is simulated. Temperatures here are distinct fixture values.
local function map(id,name,kind,parent)
    return {mapID=id,name=name,mapType=kind,parentMapID=parent,flags=0}
end
local maps={
    [1415]=map(1415,"Royaumes de l’Est",2,947),
    [1426]=map(1426,"Dun Morogh",3,1415),
    [1455]=map(1455,"Forgefer",3,1426),
    [1452]=map(1452,"Berceau-de-l’Hiver",3,1414),
    [1427]=map(1427,"Gorge des Vents brûlants",3,1415),
    [1428]=map(1428,"Steppes ardentes",3,1415),
    [1459]=map(1459,"Vallée d'Alterac",3,1415),
    [8000]=map(8000,"Galerie",5,8001),
    [8001]=map(8001,"Mine",5,1426),
}
A.climateCatalog={
    maps={[1426]=-8,[1455]=42,[1452]=-15,[1427]=25,[1428]=31,[1459]=-12},
    instances={[409]=61,[30]=-12},
    names={["Dun Morogh"]=-8,Ironforge=42,Eisenschmiede=42,["Molten Core"]=61,
        ["Blackrock Mountain"]=37,Winterquell=-15,["Searing Gorge"]=25},
    zoneNames={["Dun Morogh"]=1426,Ironforge=1455,Eisenschmiede=1455,Winterquell=1452,["Searing Gorge"]=1427},
    cityMaps={[1455]=true},
    cityNames={Ironforge=1455,Eisenschmiede=1455},
    cityOutdoors={[1455]=1426},
    areaByMap={[1426]=1,[1455]=1537},
    instanceNames={["Molten Core"]=409},
    battlegroundMaps={[1459]=30},
    outdoorNames={["Blackrock Mountain"]=37},
    outdoorAreas={[25]=37},
    subzones={[1427]={["Blackrock Mountain"]=37},[1428]={["Blackrock Mountain"]=37}},
    subzoneAreas={[1427]={[1445]=37},[1428]={[254]=37}},
    worldMaps={[2996]=-20},
}
local current,zone,real,sub
C_Map={
    GetBestMapForUnit=function(unit) if unit=="player" then return current end end,
    GetMapInfo=function(id) return maps[id] end,
    GetAreaInfo=function(id) if id==25 or id==1445 or id==254 then return "Mont Rochenoire" end end,
}
GetZoneText=function() return zone end
GetRealZoneText=function() return real end
GetSubZoneText=function() return sub end
local failures={}
local function check(case,celsius,label,source)
    local ok,got,place,how=pcall(A.readZoneClimate)
    if not ok or got~=celsius or place~=label or how~=source then
        failures[#failures+1]=("%s: expected (%s, %s, %s), got (%s, %s, %s)"):format(
            case,tostring(celsius),tostring(label),tostring(source),
            tostring(got),tostring(place),tostring(how))
    end
end

current=1455
check("UI map ID gives the local city label in a third locale",42,"Forgefer","map")
current,zone,real,sub=1426,"Dun Morogh","Dun Morogh","Forgefer"
check("city subzone beats surrounding map in another locale",42,"Forgefer","name")
sub,real="Quartier militaire","Forgefer"
check("city zone text with an unprofiled district",42,"Forgefer","name")
sub,real="Gates of Ironforge","Dun Morogh"
check("the outdoor city gate is still Dun Morogh",-8,"Dun Morogh","map")
current,sub=1452,"Forgefer"
check("a stale city label cannot reheat a distant zone",-15,"Berceau-de-l’Hiver","map")
current,zone,real,sub=8000,nil,nil,nil
check("inherit through an unmapped floor and micro map",-8,"Dun Morogh","parent")
current=8002
maps[8002]=map(8002,"Eisenschmiede",3,1415)
check("exact localized map name can identify an unlisted UI map",42,"Eisenschmiede","name")
current,zone=nil,"Berceau-de-l’Hiver"
check("raw zone names are recognized through the client's own localized map labels",-15,zone,"name")
zone=nil
check("a loading screen clears any previous place and profile",nil,nil,nil)
zone="Lieu inconnu"
check("an unknown region retains its readable local label",nil,zone,nil)
current,zone,sub=1426,"Blackrock Mountain",nil
check("stale Blackrock zone text cannot heat Dun Morogh",-8,"Dun Morogh","map")
current=1452
check("stale Blackrock zone text cannot heat Winterspring",-15,"Berceau-de-l’Hiver","map")
current=1427
check("Blackrock zone text applies on its Searing Gorge side",37,zone,"name")
current=1428
check("Blackrock zone text also applies on its Burning Steppes side",37,zone,"name")
current=nil
check("a named outdoor region can have no dedicated UI map",37,zone,"name")
current=1426
zone,sub="Dun Morogh","Molten Core"
check("an instance entrance keeps the outdoor climate",-8,"Dun Morogh","map")
current,zone,sub=nil,"Molten Core",nil
check("instance name alone cannot diagnose interior climate",nil,zone,nil)

current,zone,real,sub=1427,"Gorge des Vents brûlants",nil,"Mont Rochenoire"
check("localized landmark subzone in its verified exterior",37,sub,"name")
current,zone=1426,"Dun Morogh"
check("homonymous subzone in an unrelated region still uses its own profile",-8,zone,"map")
sub=nil
zone="Mont Rochenoire"
current=nil
check("localized area name for a region without its own UI map",37,zone,"name")

local inside,gate,instanceName,kind,instanceID
IsInInstance=function() return inside,gate end
GetInstanceInfo=function()
    return instanceName,kind,1,"Normal",5,0,false,instanceID,5,nil,false
end
current,zone,real,sub=1426,"Dun Morogh","Dun Morogh","Forgefer"
inside,gate,instanceName,kind,instanceID=true,"raid","Cœur du Magma","raid",409
check("a confirmed instance ID beats an outdoor map and localized city text",61,instanceName,"instance")
current,instanceName,kind,instanceID,gate=1459,nil,"pvp",nil,"pvp"
check("a verified battleground UI map survives a missing physical ID",-12,"Vallée d'Alterac","map")
instanceName="Autre bataille"
check("a mismatching current battle name rules out a stale battleground map",nil,instanceName,nil)
current,kind,gate=1426,"raid","raid"
instanceName,instanceID="Molten Core",nil
check("named instance with temporarily missing numeric ID",61,instanceName,"name")
instanceName,instanceID="Instance inconnue",90001
check("an unprofiled instance never borrows its entrance zone",nil,instanceName,nil)
GetRealZoneText=function(id)
    if id==90001 then return "Nouvelle instance" end
    return real
end
instanceName=nil
check("a scoped native name can label an unknown instance ID",nil,"Nouvelle instance",nil)
instanceName,kind,instanceID="Cœur du Magma","raid",409
gate="party"
check("contradictory types cannot restore the old raid",nil,nil,nil)
maps[8100]=map(8100,"Molten Core",4)
current,real=8100,"Molten Core"
check("a dungeon map and the current real-zone label agree during handoff",61,real,"name")
current,real=1426,"Dun Morogh"
GetRealZoneText=function() return real end
inside,gate,instanceName,kind,instanceID=false,"none","Royaumes de l’Est","none",0
sub=nil
check("the physical world continent does not mask the player's zone",-8,zone,"map")
instanceName,kind,instanceID="Cœur du Magma","raid",409
check("old instance metadata cannot persist after leaving the instance",-8,zone,"map")
inside,gate,instanceName,kind,instanceID=false,"none","Goulet des Chanteguerres","none",2996
check("distinct physical world variants can share another zone's UI map",-20,instanceName,"world")
IsInInstance=nil
instanceName,kind,instanceID="Cœur du Magma","raid",409
check("GetInstanceInfo alone can positively identify an instance",61,instanceName,"instance")
GetInstanceInfo=nil
current,zone,real,sub=nil,"Vallée d'Alterac",nil,nil
check("localized battleground text outside an instance has no outdoor profile",nil,zone,nil)

current,zone,real,sub=1415,nil,nil,nil
check("continent has no modeled baseline",nil,"Royaumes de l’Est",nil)
maps[8000].parentMapID=8001
maps[8001].parentMapID=8000
current=8000
check("a cycle of unknown parents terminates",nil,"Galerie",nil)

local secret=setmetatable({},{__index=function() error("private") end})
issecretvalue=function(value) return rawequal(value,secret) end
current,zone,real,sub=secret,secret,"Dun Morogh",secret
check("only public signals may identify a zone",-8,real,"name")
real=nil
check("all-private location clears the previous result",nil,nil,nil)
current=8003
maps[8003]=setmetatable({},{__index=function() error("inaccessible map info") end})
check("a map table with restricted contents fails safely",nil,nil,nil)
C_Map=nil
zone,sub="Eisenschmiede",nil
check("localized city text still works without C_Map",42,zone,"name")
zone,real,sub="Winterquell",nil,"Eisenschmiede"
check("readable exterior still rules out a stale city when the map API is absent",-15,zone,"name")
zone,sub="Dun Morogh","Eisenschmiede"
check("a city can still override its true exterior without any map API",42,sub,"name")
zone,sub="Searing Gorge","Blackrock Mountain"
check("verified landmark adjacency also works with zone text alone",37,sub,"name")
zone,real,sub="Blackrock Mountain","Winterquell",nil
check("a stale landmark cannot overrule the known region during a map outage",-15,real,"name")
GetZoneText=function() error("zone is loading") end
real=nil
check("API failures cannot retain a previous location",nil,nil,nil)

-- A loading-screen read can precede availability of the localization DB.
local ready=false
local metadataReads=0
C_Map={
    GetBestMapForUnit=function(unit) if unit=="player" then return current end end,
    GetMapInfo=function(id)
        metadataReads=metadataReads+1
        if ready then return maps[id] end
    end,
}
local clock=0
GetTime=function() return clock end
GetZoneText=function() return zone end
current,zone,real,sub=nil,nil,nil,nil
check("empty login signals do not hide later translations",nil,nil,nil)
ready=true
current,zone,real,sub=1426,"Dun Morogh","Dun Morogh","Forgefer"
check("first available zone after loading applies city text immediately",42,"Forgefer","name")
local before=metadataReads
for i=1,20 do A.readZoneClimate() end
assert(metadataReads-before<=40,"repeated reads must not enumerate the catalog or map tree")

local previousGetInfo=C_Map.GetMapInfo
C_Map.GetMapInfo=function(id) return previousGetInfo(id) end
ready=false
sub=nil
check("a public zone ID still resolves when local labels are loading",-8,zone,"map")
ready=true
sub="Forgefer"
check("crossing the threshold retries missing localizations on the same exterior map",42,sub,"name")

-- One native API may be unavailable while other public evidence still works.
current,zone,real,sub=1455,"Dun Morogh",nil,nil
C_Map={GetBestMapForUnit=function() return current end}
check("never attach a contradictory outdoor label to a known city map",42,nil,"map")
real="Eisenschmiede"
check("an agreeing zone name supplies the missing localized map label",42,real,"map")
current,zone,real,sub=nil,nil,nil,nil
GetTime=function() return {} end
C_Map={GetMapInfo=function() return nil end}
check("malformed time cannot break an otherwise empty location",nil,nil,nil)

local streamed=false
clock=0; GetTime=function() return clock end
zone,real,sub,current="Col différé",nil,nil,nil
A.climateCatalog={maps={[11]=6}}
C_Map={GetMapInfo=function(id) if streamed then return map(id,zone,3) end end}
check("stream has not supplied a label yet",nil,zone,nil)
streamed=true; clock=4
check("late map metadata is used at the next weather poll",6,zone,"name")

local duplicateName="Le passage"
A.climateCatalog={maps={[11]=5,[12]=5},ambientByMap={}}
C_Map={GetMapInfo=function(id) return map(id,duplicateName,3) end}
GetTime=function() return 0 end
zone=duplicateName
check("different map IDs with the same climate agree",5,zone,"name")
A.climateCatalog={maps={[11]=5,[12]=-7}}
check("different climates require an identifying signal",nil,zone,nil)

clock=100
GetTime=function() return clock end
A.climateCatalog={maps={[101]=24,[202]=-7},zoneNames={["Outdoor A"]=101}}
local layer=map(999,"Unlisted local layer",4)
local outside=map(101,"Outdoor A",3)
C_Map={GetBestMapForUnit=function() return current end,GetMapInfo=function(id)
    if id==999 then return layer elseif id==101 then return outside end
    return map(202,"Cold parent",3)
end}
current,zone,real,sub=999,"Outdoor A",nil,nil
check("a layer without a streamed parent can use its zone text",24,"Outdoor A","name")
layer.parentMapID=202
clock=102
check("a late parent replaces the fallback for the same location",-7,"Cold parent","parent")
current,zone=101,nil
outside.mapType=nil
check("a known ID can provisionally resolve with a missing map type",24,"Outdoor A","map")
outside.mapType=2
clock=104
check("a late continent type excludes a provisional zone result",nil,"Outdoor A",nil)
assert(#failures==0,table.concat(failures,"\n"))
print("Forever zone climate lookup passed.")
