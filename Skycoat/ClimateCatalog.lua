local _, A = ...

-- WoW Forever 1.60.1.71139. IDs describe client geography. Temperature,
-- relative humidity, loose sand and local fog are model values. See Zonenklima.md.
local c = {
    maps = {}, areaByMap = {}, names = {}, zoneNames = {},
    cityMaps = {}, cityNames = {}, cityOutdoors = {},
    instances = {}, instanceNames = {}, battlegroundMaps = {}, battlegroundZones = {}, worldMaps = {},
    shelterAreas = {}, shelterNames = {},
    outdoorAreas = {}, outdoorNames = {}, subzones = {}, subzoneAreas = {},
    ambientByMap = {}, ambientByName = {}, ambientByInstance = {}, ambientByWorld = {}, ambientByArea = {},
}
A.climateCatalog = c

-- Rows use whole percentages. API consumers receive shared, read-only
-- fractions. Sand is the availability of loose grains, independent of heat.
-- Local fog is optional. Only selected dungeons allow it indoors.
local profiles = {}
local function ambient(humidity, sand, fog, indoorFog)
    local key = humidity.."/"..sand.."/"..(fog or "")..(indoorFog and "/indoors" or "")
    if not profiles[key] then
        profiles[key] = {
            humidity = humidity / 100, sand = sand / 100,
            fog = fog and fog / 100, indoorFog = indoorFog,
        }
    end
    return profiles[key]
end

local function addNames(temp, profile, index, value, ...)
    for i = 1, select("#", ...) do
        local name = select(i, ...)
        c.names[name], c.ambientByName[name] = temp, profile
        index[name] = value
    end
end

local function zone(uiMapID, areaID, temp, profile, ...)
    c.maps[uiMapID], c.ambientByMap[uiMapID] = temp, profile
    c.areaByMap[uiMapID], c.ambientByArea[areaID] = areaID, profile
    addNames(temp, profile, c.zoneNames, uiMapID, ...)
end

local function city(uiMapID, areaID, adjoiningMapID, temp, profile, ...)
    zone(uiMapID, areaID, temp, profile, ...)
    c.cityMaps[uiMapID] = true
    c.cityOutdoors[uiMapID] = adjoiningMapID
    addNames(temp, profile, c.cityNames, uiMapID, ...)
end

-- Kalimdor
zone(1411, 14, 34, ambient(32, 26), "Durotar")
zone(1412, 215, 19, ambient(59, 0), "Mulgore")
zone(1413, 17, 30, ambient(38, 10), "The Barrens", "Das Brachland", "Brachland")
zone(1438, 141, 15, ambient(82, 0), "Teldrassil")
zone(1439, 148, 11, ambient(84, 0, 14), "Darkshore", "Dunkelküste")
zone(1440, 331, 17, ambient(83, 0), "Ashenvale", "Eschental")
zone(1441, 400, 33, ambient(26, 34), "Thousand Needles", "Tausend Nadeln")
zone(1442, 406, 9, ambient(61, 0), "Stonetalon Mountains", "Steinkrallengebirge")
zone(1443, 405, 24, ambient(39, 14), "Desolace")
zone(1444, 357, 23, ambient(87, 0), "Feralas")
zone(1445, 15, 28, ambient(94, 0, 25), "Dustwallow Marsh", "Marschen von Dustwallow", "Düstermarschen")
zone(1446, 440, 38, ambient(18, 96), "Tanaris")
zone(1447, 16, 20, ambient(74, 0), "Azshara")
zone(1448, 361, 8, ambient(76, 0), "Felwood", "Teufelswald")
zone(1449, 490, 34, ambient(96, 0, 18), "Un'Goro Crater", "Un'Goro-Krater", "Krater von Un'Goro", "Un'Goro", "Ungoro")
zone(1450, 493, 13, ambient(82, 0), "Moonglade", "Mondlichtung")
zone(1451, 1377, 36, ambient(15, 90), "Silithus")
zone(1452, 618, -18, ambient(64, 0), "Winterspring", "Winterquell")
zone(2482, 616, 5, ambient(73, 0), "Mount Hyjal", "Hyjal", "Berg Hyjal")
zone(2652, 16651, 22, ambient(55, 4), "Shen'dralas", "Shen’dralas")

-- Östliche Königreiche
zone(1416, 36, -4, ambient(62, 0), "Alterac Mountains", "Alteracgebirge")
zone(1417, 45, 14, ambient(60, 0), "Arathi Highlands", "Arathihochland")
zone(1418, 3, 35, ambient(24, 45), "Badlands", "Ödland")
zone(1419, 4, 31, ambient(28, 11), "Blasted Lands", "Verwüstete Lande")
zone(1420, 85, 9, ambient(83, 0, 50), "Tirisfal Glades", "Tirisfal")
zone(1421, 130, 10, ambient(81, 0), "Silverpine Forest", "Silberwald")
zone(1422, 28, 12, ambient(64, 0), "Western Plaguelands", "Westliche Pestländer")
zone(1423, 139, 8, ambient(59, 0), "Eastern Plaguelands", "Östliche Pestländer")
zone(1424, 267, 17, ambient(66, 0), "Hillsbrad Foothills", "Vorgebirge von Hillsbrad", "Vorgebirge des Hügellands")
zone(1425, 47, 11, ambient(76, 0), "The Hinterlands", "Hinterland", "Das Hinterland")
zone(1426, 1, -12, ambient(68, 0), "Dun Morogh")
zone(1427, 51, 41, ambient(22, 0), "Searing Gorge", "Sengende Schlucht")
zone(1428, 46, 46, ambient(19, 0), "Burning Steppes", "Brennende Steppe")
zone(1429, 12, 18, ambient(72, 0), "Elwynn Forest", "Wald von Elwynn")
zone(1430, 41, 5, ambient(57, 0), "Deadwind Pass", "Gebirgspass der Totenwinde")
zone(1431, 10, 10, ambient(86, 0, 75), "Duskwood", "Dämmerwald")
zone(1432, 38, 9, ambient(71, 0), "Loch Modan")
zone(1433, 44, 21, ambient(59, 0), "Redridge Mountains", "Rotkammgebirge")
zone(1434, 33, 32, ambient(95, 0), "Stranglethorn Vale", "Schlingendorntal", "Stranglethorn")
zone(1435, 8, 27, ambient(96, 0, 28), "Swamp of Sorrows", "Sümpfe des Elends")
zone(1436, 40, 23, ambient(49, 2), "Westfall")
zone(1437, 11, 16, ambient(93, 0), "Wetlands", "Sumpfland")
zone(2548, 16591, 20, ambient(78, 0), "Riverglades", "The Riverglades", "Flusslande", "Die Flusslande")

-- Insel Zephras has its own world. UiMap 2665 is its taxi map (System 1).
zone(2521, 16593, 14, ambient(69, 0), "Zephras Isle", "Insel Zephras")

-- Cities have continent-level UI parents. The separate adjoining zone
-- confines an exact local city-name match to the correct geographic area.
city(1453, 1519, 1429, 20, ambient(64, 0), "Stormwind City", "Stormwind", "Sturmwind")
city(1454, 1637, 1411, 37, ambient(28, 0), "Orgrimmar")
city(1455, 1537, 1426, 42, ambient(23, 0), "Ironforge", "Eisenschmiede")
city(1456, 1638, 1412, 17, ambient(54, 0), "Thunder Bluff", "Donnerfels")
city(1457, 1657, 1438, 16, ambient(79, 0), "Darnassus")
city(1458, 1497, 1420, 12, ambient(88, 0), "Undercity", "Unterstadt")

-- Each battleground has a UI map and an independent physical Map record.
local function battleground(uiMapID, areaID, physicalID, temp, profile, ...)
    zone(uiMapID, areaID, temp, profile, ...)
    c.battlegroundMaps[uiMapID] = physicalID
    c.battlegroundZones[physicalID] = uiMapID
    c.instances[physicalID], c.ambientByInstance[physicalID] = temp, profile
    addNames(temp, profile, c.instanceNames, physicalID, ...)
end
battleground(1459, 2597, 30, -14, ambient(63, 0), "Alterac Valley", "Alteractal")
battleground(1460, 3277, 489, 17, ambient(66, 0), "Warsong Gulch", "Warsongschlucht", "Kriegshymnenschlucht")
battleground(1461, 3358, 529, 16, ambient(65, 0), "Arathi Basin", "Arathibecken")
battleground(2524, 16606, 2997, 29, ambient(84, 23), "Darkspear Islands", "Darkspear-Inseln", "Dunkelspeerinseln")

-- These covered sites keep the surrounding zone's frost. Scope each exact
-- AreaTable label to its UI map, since both gate passes also exist in Loch Modan.
local function coldShelter(uiMapID, areaID, ...)
    c.shelterAreas[areaID] = uiMapID
    for i = 1, select("#", ...) do c.shelterNames[select(i, ...)] = uiMapID end
end
coldShelter(1426, 800, "Coldridge Pass", "Eisklamm", "Eisklammpass", "Gebirgspass", "Gebirgspass von Dun Morogh")
coldShelter(1426, 805, "South Gate Pass", "Südtorpass")
coldShelter(1426, 807, "North Gate Pass", "Nordtorpass")
coldShelter(1426, 135, "Frostmane Hold", "Höhle der Frostmähnen")
coldShelter(1426, 136, "The Grizzled Den", "Der Graufelsbau")
coldShelter(1416, 277, "The Foothill Caverns", "Die Vorgebirgshöhlen")
coldShelter(1416, 282, "Crushridge Hold", "Trümmergrathöhle")
coldShelter(1416, 283, "Slaughter Hollow", "Schlächtergrotte")
coldShelter(1416, 1683, "Growless Cave", "Eisfellhöhle")
coldShelter(1452, 2245, "Mazthoril")
coldShelter(1452, 2247, "Ice Thistle Hills", "Eisdistelberge")
coldShelter(1452, 3139, "Moon Horror Den", "Mondschreckensbau")
coldShelter(1459, 2960, "Icewing Pass", "Eisschwingenpass")
coldShelter(1459, 3017, "Frost Dagger Pass", "Frostdolchpass")
coldShelter(1459, 3058, "Icewing Cavern", "Eisschwingenhöhle")
coldShelter(1459, 3298, "Frostwolf Pass", "Frostwolfpass")
coldShelter(1459, 3299, "Dun Baldar Pass", "Pass von Dun Baldar")
coldShelter(1459, 3337, "Wildpaw Cavern", "Höhle der Wildpfoten")

-- Physical Map IDs (GetInstanceInfo return 8). The client has no native
-- dungeon-floor UiMap for these places. Different names may denote a wing.
local function instance(id, temp, profile, ...)
    c.instances[id], c.ambientByInstance[id] = temp, profile
    addNames(temp, profile, c.instanceNames, id, ...)
end

-- Dungeons and raids from the original continents
instance(33, 9, ambient(79, 0, 16, true), "Shadowfang Keep", "Burg Shadowfang", "Burg Schattenfang")
instance(34, 15, ambient(77, 0), "Stormwind Stockade", "The Stockade",
    "Verlies von Stormwind", "Verlies von Sturmwind", "Das Verlies")
instance(36, 13, ambient(84, 0), "Deadmines", "The Deadmines", "Todesminen", "Die Todesminen")
instance(43, 24, ambient(93, 0, 14, true), "Wailing Caverns", "Höhlen des Wehklagens")
instance(47, 26, ambient(65, 0), "Razorfen Kraul", "Kral von Razorfen", "Kral der Klingenhauer")
instance(48, 12, ambient(95, 0, 18, true), "Blackfathom Deeps", "Blackfathom-Tiefe", "Tiefschwarze Grotte")
instance(70, 18, ambient(36, 18), "Uldaman")
instance(90, 24, ambient(51, 0), "Gnomeregan")
instance(109, 21, ambient(97, 0, 24, true), "Sunken Temple", "The Temple of Atal'Hakkar", "Temple of Atal'Hakkar",
    "Versunkener Tempel", "Der Tempel von Atal'Hakkar")
instance(129, 16, ambient(68, 0), "Razorfen Downs", "Hügel von Razorfen", "Hügel der Klingenhauer")
instance(189, 14, ambient(61, 0), "Scarlet Monastery", "Scharlachrotes Kloster", "Das Scharlachrote Kloster")

-- All four wings share 189. Keep the unqualified monastery clear, including
-- when the client cannot provide any more specific location information.
local graveyard = {
    name = "Scarlet Monastery - Graveyard", profile = ambient(61, 0, 50, true),
    lfg = {[18]=true, [163]=false, [164]=false, [165]=false},
    labels = {
        ["Graveyard"]=true, ["Friedhof"]=true,
        ["Scarlet Monastery - Graveyard"]=true, ["Scharlachrotes Kloster - Friedhof"]=true,
        ["Scarlet Monastery: Graveyard"]=true, ["Scharlachrotes Kloster: Friedhof"]=true,
        ["Scarlet Monastery (Graveyard)"]=true, ["Scharlachrotes Kloster (Friedhof)"]=true,
    },
    -- On map 189 only the graveyard is in this cluster. Accept either
    -- world-axis convention. See Zonenklima.md for the reference points.
    contains = function(x, y)
        if x<y then x,y=y,x end
        return x>=1600 and x<=2000 and y>=950 and y<=1500
    end,
}
c.instanceWings = {[189]=graveyard}
addNames(c.instances[189], graveyard.profile, c.instanceNames, 189,
    graveyard.name, "Scharlachrotes Kloster - Friedhof")

instance(209, 39, ambient(17, 92), "Zul'Farrak")
instance(229, 39, ambient(27, 0), "Blackrock Spire", "Upper Blackrock Spire", "Lower Blackrock Spire",
    "Blackrockspitze", "Schwarzfelsspitze", "Obere Schwarzfelsspitze", "Untere Schwarzfelsspitze")
instance(230, 48, ambient(21, 0), "Blackrock Depths", "Blackrocktiefen", "Schwarzfelstiefen")
instance(249, 47, ambient(53, 0), "Onyxia's Lair", "Onyxias Hort")
instance(289, 4, ambient(87, 0), "Scholomance")
instance(309, 32, ambient(95, 0), "Zul'Gurub")
instance(329, 30, ambient(33, 0), "Stratholme")
instance(349, 20, ambient(89, 0), "Maraudon")
instance(389, 49, ambient(18, 0), "Ragefire Chasm", "Ragefireabgrund", "Der Flammenschlund", "Flammenschlund")
instance(409, 62, ambient(12, 0), "Molten Core", "The Molten Core", "Geschmolzener Kern", "Der Geschmolzene Kern")
instance(429, 17, ambient(81, 0), "Dire Maul", "Düsterbruch")
instance(469, 43, ambient(32, 0), "Blackwing Lair", "Pechschwingenhort")
instance(509, 36, ambient(19, 84), "Ruins of Ahn'Qiraj", "Ruinen von Ahn'Qiraj")
instance(531, 28, ambient(48, 14), "Ahn'Qiraj Temple", "Ahn'Qiraj", "Temple of Ahn'Qiraj", "Tempel von Ahn'Qiraj")
instance(533, -9, ambient(54, 0), "Naxxramas")

-- All nine dungeons announced for Forever
instance(3065, 25, ambient(54, 0), "The Hall of Thanes", "Hall of Thanes", "Halle der Thanen", "Die Halle der Thanen")
instance(2999, 8, ambient(84, 0, 50, true), "Ruins of Lordaeron", "Ruinen von Lordaeron")
instance(2998, 17, ambient(82, 0), "Excavation Site: Wetlands", "Ausgrabungsstätte: Sumpfland", "Ausgrabungsstätte")
instance(2959, 17, ambient(58, 0), "City of Dalaran", "Stadt Dalaran", "Dalaran")
instance(2970, 23, ambient(98, 0), "The Drowned City", "Drowned City", "Die Versunkene Stadt", "Versunkene Stadt")
instance(3039, 22, ambient(68, 0), "Krol'dok Stronghold", "Feste Krol'dok", "Festung Krol'dok")
instance(2994, 20, ambient(83, 0), "Alcaz Prison", "Gefängnis von Alcaz", "Das Gefängnis von Alcaz", "Alcaz-Gefängnis")
instance(2974, 10, ambient(77, 0), "Blackmaw Hold", "Schwarzschlundfeste")
instance(3001, 25, ambient(65, 0), "The Shaper's Terrace", "Shaper's Terrace", "Terrasse des Formers", "Die Terrasse des Formers")

-- Additional named maps in the client. A record also exists for each of
-- these inherited or unannounced instances independently of realm access.
instance(169, 19, ambient(90, 0), "Emerald Dream", "Smaragdgrüner Traum")
instance(269, 19, ambient(54, 12), "Caverns of Time", "Höhlen der Zeit", "Die Höhlen der Zeit")
instance(2720, 44, ambient(18, 0), "The Searing Basin", "Das Sengende Becken")
instance(2784, 26, ambient(70, 0), "Demon Fall Canyon", "Demonfall-Canyon")
instance(2789, 34, ambient(36, 0), "The Tainted Scar", "Die Faulende Narbe")
instance(2791, 15, ambient(79, 0), "Storm Cliffs", "Sturmklippen")
instance(2804, 36, ambient(26, 74), "The Crystal Vale", "Das Kristalltal")
instance(2806, 10, ambient(78, 0), "Shadow Hold", "Schattenfeste")
instance(2807, 29, ambient(35, 0), "Burning of Andorhal", "The Burning of Andorhal", "Brand von Andorhal")
instance(2817, -7, ambient(72, 0), "Starfall Barrow Den", "Grabhügel von Starfall")
instance(2832, 10, ambient(86, 0), "Nightmare Grove", "Alptraumhain")
-- Some instances share the name and climate of an outdoor zone. Keep its
-- ordinary map aliases available outdoors and use them inside a confirmed copy.
c.instancedZones = {[1430] = 2853}
for zoneID,instanceID in pairs(c.instancedZones) do
    c.instances[instanceID], c.ambientByInstance[instanceID] = c.maps[zoneID], c.ambientByMap[zoneID]
end
instance(2856, 12, ambient(63, 0), "Scarlet Enclave", "Scharlachrote Enklave")
instance(2875, 5, ambient(86, 0), "Karazhan Crypts", "Karazhangruften", "Krypten von Karazhan")
instance(2902, 37, ambient(17, 90), "The Scarab Dais", "Die Skarabäushöhe")
c.instances[2921], c.ambientByInstance[2921] = c.instances[533], c.ambientByInstance[533]  -- Naxxramas
instance(3109, 12, ambient(75, 0), "Manor Mistmantle", "Anwesen der Mistmantles")
instance(3005, 11, ambient(84, 0), "Battle for Gilneas", "Die Schlacht um Gilneas", "Schlacht um Gilneas")

-- Forever Achievement.Instance_ID, builds 71139 and 71309: boss-kill
-- statistics 63580 (The Wild King) and 63581 (Sonya Darkhallow).
instance(2981, -8, ambient(62, 0), "Hyjal Summit", "Hyjalgipfel",
    "Sommet d’Hyjal", "Sommet d'Hyjal", "Cima Hyjal", "Pico Hyjal", "Вершина Хиджала", "하이잘 정상", "海加爾山之巔", "海加尔峰")
instance(3052, 8, ambient(86, 0), "The Barrow Deeps", "Barrow Deeps", "Tiefengrabhügel", "Die Tiefengrabhügel",
    "Les profondeurs des Saisons", "Profondeurs des Saisons", "Cavernas del Túmulo", "Profundezas Tumulares",
    "Глубины курганов", "지하 심굴", "地深獸穴", "深穴")
-- Half-Pint Tavern has an AreaTable row and encounter rows in 71139. The
-- physical Map record is absent. Only the exact instance name is used.
addNames(21, ambient(55, 0), c.instanceNames, true, "Half-Pint Tavern", "Taverne zur halben Maß")

-- For a named outdoor landmark, each scope maps its geographic UiMap ID to
-- a localized AreaTable label. Most scopes are same-name child records.
local function outdoor(areaID, scopes, temp, profile, ...)
    c.outdoorAreas[areaID], c.ambientByArea[areaID] = temp, profile
    addNames(temp, profile, c.outdoorNames, temp, ...)
    for uiMapID, childAreaID in pairs(scopes) do
        local byName = c.subzones[uiMapID] or {}
        local byArea = c.subzoneAreas[uiMapID] or {}
        addNames(temp, profile, byName, temp, ...)
        byArea[childAreaID], c.ambientByArea[childAreaID] = temp, profile
        c.subzones[uiMapID], c.subzoneAreas[uiMapID] = byName, byArea
    end
end
outdoor(25, {[1428]=254, [1427]=1445}, 48, ambient(16, 0),
    "Blackrock Mountain", "Der Blackrock", "Blackrock", "Der Schwarzfels", "Schwarzfels")
outdoor(170, {[1421]=1338, [1416]=1339}, 9, ambient(90, 0), "Lordamere Lake", "Der Lordameresee", "Lordameresee")
outdoor(214, {
    [1445]=2318, [1413]=2319, [1411]=2320, [1447]=2321, [1434]=2339,
    [1436]=2364, [1437]=2365, [1424]=2397, [1421]=2398, [1420]=2399,
}, 17, ambient(91, 0), "The Great Sea", "Das große Meer", "Das Große Meer")
c.outdoorAreas[332], c.ambientByArea[332] = c.outdoorAreas[214], c.ambientByArea[214]  -- Great Sea
outdoor(269, {[1437]=836, [1432]=837}, 8, ambient(68, 0), "Dun Algaz")
outdoor(293, {[1424]=1057, [1417]=1857}, 13, ambient(64, 0), "Thoradin's Wall", "Thoradinswall", "Thoradins Wall")
outdoor(308, {[1425]=2400, [1417]=2401, [1437]=2402, [1435]=2403, [1423]=16361, [2548]=16820},
    14, ambient(89, 0), "The Forbidding Sea", "Das Verbotene Meer")
outdoor(330, {[1417]=880, [1437]=881}, 12, ambient(83, 0), "Thandol Span", "Thandol-Übergang", "Thandolübergang")
outdoor(377, {[1411]=814, [1413]=815, [1447]=878, [1440]=879}, 25, ambient(83, 0), "Southfury River", "Der Südstrom", "Südstrom")
outdoor(457, {[1438]=2322, [1444]=2323, [1443]=2324, [1440]=2325, [1439]=2326, [1451]=2477},
    15, ambient(92, 0), "The Veiled Sea", "Das verhüllte Meer")
-- Gadgetzan is a town within Tanaris and shares its desert climate.
outdoor(976, {[1446]=976}, c.maps[1446], c.ambientByMap[1446], "Gadgetzan")
outdoor(1941, {[1446]=2300}, 19, ambient(54, 12), "Caverns of Time", "Höhlen der Zeit", "Die Höhlen der Zeit")
outdoor(3478, {[1451]=3478}, 38, ambient(16, 88), "Gates of Ahn'Qiraj", "Tore von Ahn'Qiraj")
outdoor(16876, {[1437]=118}, 17, ambient(81, 0), "Whelgar's Excavation Site", "Whelgars Ausgrabungsstätte")
outdoor(17066, {}, 24, ambient(94, 0), "Shark-Infested Waters", "Haiverseuchte Gewässer")
outdoor(16756, {}, 11, ambient(84, 0), "Ruins of Gilneas", "Ruinen von Gilneas")
outdoor(17065, {}, 13, ambient(82, 0), "Gilneas")
outdoor(408, {}, 28, ambient(88, 15), "Gillijim's Isle", "Gillijims Insel")
outdoor(409, {}, 27, ambient(89, 17), "Island of Doctor Lapidis", "Insel des Doktor Lapidis")
outdoor(21, {}, 14, ambient(82, 0), "Kul Tiras")
outdoor(279, {[1416]=279}, 17, ambient(58, 0), "Dalaran") -- outdoor city area in the Alterac Mountains

-- These have individual physical maps even though their Map.InstanceType
-- is world (0). Continents 0/1 each contain many climates and stay unset.
local function world(id, temp, profile, ...)
    c.worldMaps[id], c.ambientByWorld[id] = temp, profile
    addNames(temp, profile, c.outdoorNames, temp, ...)
end
world(37, 19, ambient(72, 0), "Azshara Crater", "Krater von Azshara")
world(369, 17, ambient(57, 0), "Deeprun Tram", "Tiefenbahn", "Die Tiefenbahn")
world(449, 20, ambient(57, 0), "Alliance PVP Barracks", "Champions' Hall", "Halle der Champions")
world(450, 31, ambient(34, 0), "Horde PVP Barracks", "Hall of Legends", "Halle der Legenden")
world(2980, 17, ambient(58, 0), "Dalaran City", "Dalaran")
world(2995, 5, ambient(73, 0), "Hyjal Crater", "Der Hyjalkrater", "Hyjalkrater")
world(2996, -11, ambient(72, 0), "Warsong Gulch (Winter)", "Warsongschlucht (Winter)", "Kriegshymnenschlucht (Winter)")
world(3217, 9, ambient(52, 0), "Dalaran Skycuter", "Dalaran Skycutter", "Himmelsschneider von Dalaran")
world(3218, 12, ambient(47, 0), "Mulgore Skycuter", "Mulgore Skycutter", "Himmelsschneider von Mulgore")
c.worldMaps[2991], c.ambientByWorld[2991] = c.maps[2521], c.ambientByMap[2521]
world(2868, c.maps[1423], c.ambientByMap[1423], "Eastern Plaguelands (Scarlet Raid Phase)", "Östliche Pestländer (Scharlachrote Schlachtzugsphase)")
