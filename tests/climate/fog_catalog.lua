local A = {}
assert(loadfile("Skycoat/Climate/ClimateCatalog.lua"))("Skycoat", A)
local c = A.climateCatalog

-- Un'Goro and the Swamp of Sorrows share humidity and sand, but differ in fog.
local zones = {[1420]=.50, [1431]=.75, [1435]=.28, [1439]=.14, [1445]=.25, [1449]=.18}
local dungeons = {[33]=.16, [43]=.14, [48]=.18, [109]=.24, [2999]=.50}
local areas = {}
for id, fog in pairs(zones) do
    assert(c.ambientByMap[id].fog == fog, "Missing zone fog for "..id)
    areas[c.areaByMap[id]] = fog
end
for id, fog in pairs(dungeons) do
    assert(c.ambientByInstance[id].fog == fog, "Missing dungeon fog for "..id)
end

local function check(profile, where, outdoor, indoor)
    assert(profile.fog == (outdoor or indoor), "Wrong local fog for "..where)
    assert(profile.indoorFog == (indoor and true), "Wrong indoor fog permission for "..where)
end
for id, p in pairs(c.ambientByMap) do check(p, id, zones[id]) end
for id, p in pairs(c.ambientByArea) do check(p, id, areas[id]) end
for id, p in pairs(c.ambientByWorld) do check(p, id) end
for id, p in pairs(c.ambientByInstance) do check(p, id, nil, dungeons[id]) end
for name, p in pairs(c.ambientByName) do
    local wing = name == "Scarlet Monastery - Graveyard" or name == "Scharlachrotes Kloster - Friedhof"
    check(p, name, zones[c.zoneNames[name]], wing and .50 or dungeons[c.instanceNames[name]])
end
print("Local fog is confined to the selected zones, dungeons and their aliases.")
