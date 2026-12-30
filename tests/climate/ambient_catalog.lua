local A = {}
for _, file in ipairs({"Core/Live", "Climate/ClimateCatalog", "Climate/ZoneClimate"}) do
    assert(loadfile("Skycoat/"..file..".lua"))("Skycoat", A)
end
local c = A.climateCatalog

local function valid(profile, where)
    assert(type(profile) == "table", "Missing ambient profile for "..tostring(where))
    for _, key in ipairs({"humidity", "sand"}) do
        local v = profile[key]
        assert(type(v) == "number" and v >= 0 and v <= 1, "Invalid "..key.." for "..tostring(where))
    end
    return profile
end

-- A named preview and a live native map must select the same authored place.
assert(type(c.ambientByMap) == "table", "Native maps need humidity and sand")
assert(type(c.ambientByName) == "table", "Named previews need humidity and sand")
for id, area in pairs(c.areaByMap) do
    valid(c.ambientByMap[id], id)
    assert(c.ambientByArea[area] == c.ambientByMap[id], "Area and UI map disagree for "..id)
end
for name in pairs(c.names) do valid(c.ambientByName[name], name) end
for name, id in pairs(c.zoneNames) do assert(c.ambientByName[name] == c.ambientByMap[id], name) end
for _, pair in ipairs({
    {1434, "Schlingendorntal"}, {1434, "Stranglethorn Vale"}, {1434, "Stranglethorn"},
    {1449, "Un'Goro Crater"}, {1449, "Un'Goro-Krater"}, {1449, "Un'Goro"}, {1449, "Ungoro"},
    {1455, "Ironforge"}, {1455, "Eisenschmiede"}, {1446, "Gadgetzan"},
}) do
    assert(c.ambientByName[pair[2]] == c.ambientByMap[pair[1]] and c.names[pair[2]] == c.maps[pair[1]], pair[2])
end
for _, id in ipairs({1434, 1449}) do
    local p = c.ambientByMap[id]
    assert(p.humidity >= .92 and p.humidity <= .97 and p.sand == 0, "Humid jungle "..id)
end
for _, id in ipairs({1446, 1451}) do
    local p = c.ambientByMap[id]
    assert(p.humidity <= .25 and p.sand >= .80, "Dry sand desert "..id)
end
assert(c.ambientByMap[1455].humidity <= .30 and c.ambientByMap[1455].sand == 0, "Forge air and stone floor")
assert(c.ambientByMap[1428].sand == 0 and c.ambientByMap[1426].sand == 0, "Volcanic rock and snow")

-- Only client location functions are simulated. The catalog and resolver are real.
local current, zone, sub, instanceName, instanceID
local kind = "none"
local mapNames = {[1455]="Forgefer", [1449]="Cratère d'Un’Goro", [1459]="Vallée d'Alterac"}
local areaNames = {[25]="Mont Rochenoire", [1445]="Mont Rochenoire", [254]="Mont Rochenoire", [976]="Gadgetzan local",
    [214]="Grande mer", [332]="Grande mer", [2339]="Grande mer"}
C_Map = {
    GetBestMapForUnit = function(unit) if unit == "player" then return current end end,
    GetMapInfo = function(id)
        if id == 80000 then return {mapID=id, name="Grotte", mapType=5, parentMapID=1449, flags=0} end
        if id == 80002 then return {mapID=id, name="Forgefer", mapType=4, parentMapID=1415, flags=0} end
        if mapNames[id] then return {mapID=id, name=mapNames[id], mapType=3, parentMapID=1414, flags=0} end
    end,
    GetAreaInfo = function(id) return areaNames[id] end,
}
GetZoneText = function() return zone end
GetRealZoneText = function(id) if not id then return zone end end
GetSubZoneText = function() return sub end
IsInInstance = function() return kind ~= "none", kind end
GetInstanceInfo = function() return instanceName, kind, 0, "", 0, 0, false, instanceID end

local function match(ambient, source, where)
    local temp, place, how, profile = A.readZoneClimate()
    assert(profile == ambient and how == source, "Wrong ambient result for "..tostring(where or place))
    return temp
end
for id, temp in pairs(c.maps) do
    current = id
    assert(match(c.ambientByMap[id], "map", id) == temp)
end
current = 80000
match(c.ambientByMap[1449], "parent", "unlisted jungle floor")
current = 80002
match(c.ambientByMap[1455], "name", "city map recognized by its localized name")
current, zone = nil, "Cratère d'Un’Goro"
match(c.ambientByMap[1449], "name")
current, zone, sub = 1426, "Dun Morogh", "Forgefer"
match(c.ambientByMap[1455], "name")
current, zone = 1452, "Winterquell"
match(c.ambientByMap[1452], "map")
-- A desert town keeps Tanaris's sand even when only the town label is available.
current, zone, sub = nil, "Gadgetzan", nil
match(c.ambientByMap[1446], "name")
current, zone, sub = 1446, "Tanaris", "Gadgetzan local"
assert(select(2, A.readZoneClimate()) == sub)
match(c.ambientByMap[1446], "name")
sub = "Caverns of Time"
match(c.ambientByName[sub], "name")
current, zone, sub = 1426, "Dun Morogh", "Gadgetzan"
match(c.ambientByMap[1426], "map")
current, zone, sub = 1427, "Searing Gorge", "Mont Rochenoire"
match(c.ambientByName["Blackrock Mountain"], "name")
current, zone, sub = nil, sub, nil
match(c.ambientByName["Blackrock Mountain"], "name")
zone = "Grande mer"
match(c.ambientByName["The Great Sea"], "name")
current, zone, sub = 1434, "Schlingendorntal", "Grande mer"
match(c.ambientByName["The Great Sea"], "name")
current, zone, sub = 1449, "Un'Goro", "Grande mer"
match(c.ambientByMap[1449], "map")
zone = nil
for id, names in pairs(c.subzones) do
    current = id
    for name, degrees in pairs(names) do
        sub = name
        assert(match(c.ambientByName[name], "name", name) == degrees)
    end
end

-- Physical map IDs work in every locale, including maps sharing a UI outline.
local pvp = {[30]=true,[489]=true,[529]=true,[2997]=true,[3005]=true}
local raids = {[169]=true,[249]=true,[309]=true,[409]=true,[469]=true,[509]=true,[531]=true,[533]=true,
    [2789]=true,[2791]=true,[2804]=true,[2832]=true,[2856]=true}
current, zone, sub, instanceName = 1446, "Tanaris", nil, "Nom du client"
for id, degrees in pairs(c.instances) do
    instanceID, kind = id, pvp[id] and "pvp" or raids[id] and "raid" or "party"
    local temp, _, source, profile = A.readZoneClimate()
    valid(profile, id)
    assert(source == "instance" and temp == degrees)
    for name, namedID in pairs(c.instanceNames) do
        if namedID == id then
            local wing = c.instanceWings[id]
            local expected = wing and wing.labels[name] and wing.profile or profile
            assert(expected == c.ambientByName[name], name)
        end
    end
end
instanceID, instanceName, current, kind = nil, nil, 1459, "pvp"
match(c.ambientByMap[1459], "map")
current, zone = nil, "Vallée d'Alterac"
match(c.ambientByMap[1459], "name")
for name, id in pairs(c.instanceNames) do
    instanceName, kind = name, pvp[id] and "pvp" or raids[id] and "raid" or "party"
    match(c.ambientByName[name], "name", name)
end
kind, instanceID, instanceName = "none", nil, nil
for _, pair in ipairs({
    {37, "Azshara Crater"}, {369, "Deeprun Tram"}, {449, "Champions' Hall"}, {450, "Hall of Legends"},
    {2868, "Eastern Plaguelands"}, {2980, "Dalaran"}, {2991, "Insel Zephras"}, {2995, "Hyjal Crater"},
    {2996, "Warsong Gulch (Winter)"}, {3217, "Dalaran Skycutter"}, {3218, "Mulgore Skycutter"},
}) do
    instanceID = pair[1]
    assert(match(c.ambientByName[pair[2]], "world", pair[1]) == c.worldMaps[pair[1]])
end
current, zone, instanceID = nil, "Lieu inconnu", nil
assert(match(nil, nil) == nil)
assert(select("#", A.readZoneClimate()) == 4, "Unknown outdoor place returns a fourth, nil profile")
kind, current, instanceName, instanceID = "party", 1446, "Instance inconnue", 80001
assert(match(nil, nil) == nil)
assert(select("#", A.readZoneClimate()) == 4, "Unknown instance returns a fourth, nil profile")
print("Forever ambient catalog, locale fallbacks and geographic inheritance passed.")
