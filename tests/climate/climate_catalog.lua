local A = {}
assert(loadfile("Skycoat/Climate/ClimateCatalog.lua"))("Skycoat", A)
local c = assert(A.climateCatalog)

-- The two continent maps sit in the middle of the Classic UI map ID run.
-- Forever adds four outdoor zone maps and one island battleground.
local native = {[2482]=true, [2521]=true, [2524]=true, [2548]=true, [2652]=true}
for id = 1411, 1461 do
    if id ~= 1414 and id ~= 1415 then native[id] = true end
end
local total = 0
for id in pairs(native) do
    assert(type(c.maps[id]) == "number" and type(c.areaByMap[id]) == "number", "Missing UI map "..id)
    total = total + 1
end
assert(total == 54)
for id in pairs(c.maps) do assert(native[id], "Unexpected UI map "..id) end
for _, id in ipairs({1, 84, 87, 226, 409, 947, 1414, 1415, 1463, 1464, 2665}) do
    assert(c.maps[id] == nil, "Continent, taxi, foreign or physical ID used as a zone UI map")
end

local function checkPhysicalIDs(lookup, expectedIDs)
    local remaining = {}
    for id in pairs(lookup) do remaining[id] = true end
    for _, id in ipairs(expectedIDs) do
        assert(remaining[id] and type(lookup[id]) == "number", "Missing physical map "..id)
        remaining[id] = nil
    end
    assert(next(remaining) == nil, "Unexpected physical map")
end
-- 57 Map rows plus the two raid Instance_ID values in Achievement 63580/63581.
checkPhysicalIDs(c.instances, {
    30, 33, 34, 36, 43, 47, 48, 70, 90, 109, 129, 169, 189, 209, 229,
    230, 249, 269, 289, 309, 329, 349, 389, 409, 429, 469, 489, 509, 529,
    531, 533, 2720, 2784, 2789, 2791, 2804, 2806, 2807, 2817, 2832, 2853,
    2856, 2875, 2902, 2921, 2959, 2970, 2974, 2994, 2997, 2998, 2999,
    2981, 3001, 3005, 3039, 3052, 3065, 3109,
})
checkPhysicalIDs(c.worldMaps, {37, 369, 449, 450, 2868, 2980, 2991, 2995, 2996, 3217, 3218})

local function aliases(temp, ...)
    for i = 1, select("#", ...) do
        local name = select(i, ...)
        assert(c.names[name] == temp, "Missing or inconsistent alias: "..name)
    end
end
assert(c.maps[1426] < 0 and c.maps[1452] < c.maps[1426] and c.maps[1455] >= 35)
assert(c.maps[1446] > c.maps[1429] and c.maps[1428] > c.maps[1446])
aliases(c.maps[1426], "Dun Morogh")
aliases(c.maps[1452], "Winterspring", "Winterquell")
aliases(c.maps[1455], "Ironforge", "Eisenschmiede")
aliases(c.maps[2482], "Mount Hyjal", "Hyjal")
aliases(c.maps[2521], "Zephras Isle", "Insel Zephras")
aliases(c.maps[2548], "Riverglades", "The Riverglades", "Flusslande")
aliases(c.maps[2652], "Shen'dralas")
assert(c.zoneNames.Winterquell == 1452 and c.zoneNames["Flusslande"] == 2548)
assert(c.cityNames.Eisenschmiede == 1455 and c.areaByMap[1455] == 1537)
local surrounds = {[1453]=1429, [1454]=1411, [1455]=1426, [1456]=1412, [1457]=1438, [1458]=1420}
for id, outdoors in pairs(surrounds) do
    assert(c.cityMaps[id] and c.cityOutdoors[id] == outdoors and c.maps[outdoors])
end

-- No dungeon has a native floor UiMap in this build. Zone and physical IDs
-- must remain distinct, including the two Warsong versions.
assert(c.instances[409] > c.maps[1455] and c.instances[533] < 0)
assert(c.instances[3065] and c.instances[2998] and c.instances[2959] and c.instances[2974])
assert(c.instances[2997] == c.maps[2524] and c.instances[489] == c.maps[1460])
assert(c.battlegroundMaps[1459] == 30 and c.battlegroundMaps[1460] == 489
    and c.battlegroundMaps[1461] == 529 and c.battlegroundMaps[2524] == 2997)
assert(c.worldMaps[2996] < 0 and c.worldMaps[2991] == c.maps[2521])
assert(c.worldMaps[0] == nil and c.worldMaps[1] == nil)
assert(c.instanceNames["The Hall of Thanes"] == 3065 and c.instanceNames["Ruinen von Lordaeron"] == 2999)
assert(c.instances[34] and c.maps[34] == nil and c.instances[1455] == nil)
-- The Blackrock portal and city thresholds must work independently of
-- adjacent outdoor zones, and every named climate must also work as a probe.
assert(c.outdoorNames["Blackrock Mountain"] >= 35 and c.outdoorNames["Thandol Span"])
assert(c.subzoneAreas[1428][254] == c.subzoneAreas[1427][1445])
assert(c.subzoneAreas[1451][3478] == c.outdoorNames["Tore von Ahn'Qiraj"])
assert(c.subzoneAreas[1416][279] == c.worldMaps[2980])
assert(c.subzones[1426] == nil and c.subzones[1452] == nil)
assert(c.worldMaps[2980] and c.instances[2959])
for _,name in ipairs({"Sommet d’Hyjal","Cima Hyjal","Pico Hyjal","Вершина Хиджала","하이잘 정상","海加爾山之巔","海加尔峰"}) do
    assert(c.instanceNames[name] and c.names[name]==-8,name)
end
for _,name in ipairs({"Les profondeurs des Saisons","Cavernas del Túmulo","Profundezas Tumulares","Глубины курганов","지하 심굴","地深獸穴","深穴"}) do
    assert(c.instanceNames[name] and c.names[name]==8,name)
end
for name, temp in pairs(c.outdoorNames) do assert(temp == c.names[name]) end
for name, id in pairs(c.instanceNames) do
    if type(id) == "number" then assert(c.instances[id] == c.names[name], name) end
end
print("Forever-Klimakatalog mit 54 nativen Gebietskarten, getrennten Karten-IDs und Ortsnamen geprüft.")
