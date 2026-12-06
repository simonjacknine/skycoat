local _, A = ...
local empty={}

local function public(value)
    return not issecretvalue or not issecretvalue(value)
end

local function label(value)
    if public(value) and type(value)=="string" and value:find("%S") then return value end
end

local function locationID(value)
    if A.finite(value) and value>0 and value==math.floor(value) then return value end
end

local function degrees(index,key)
    local value=index and key and index[key]
    if A.finite(value) then return value end
end

local function read(func,...)
    if type(func)~="function" then return end
    local ok,value=pcall(func,...)
    if ok and public(value) then return value end
end

local function mapFields(getInfo,id)
    local info=getInfo(id)
    if not public(info) or type(info)~="table" or (issecrettable and issecrettable(info))
        or (canaccesstable and not canaccesstable(info)) then return end
    local reportedID=info.mapID
    if not public(reportedID) or (reportedID~=nil and reportedID~=id) then return end
    return label(info.name),A.finite(info.mapType) and info.mapType or nil,locationID(info.parentMapID)
end

local function mapInfo(api,id)
    if not id or type(api.GetMapInfo)~="function" then return end
    local ok,name,kind,parent=pcall(mapFields,api.GetMapInfo,id)
    if ok then return name,kind,parent end
end

local function remember(index,name,value)
    if not name then return end
    if index[name]==nil then index[name]=value
    elseif index[name]~=value then index[name]=false end
end

-- Only catalogued IDs need translation. Retain successful DB reads, and
-- retry missing labels after a location change or a minute in the same place.
local aliases
local function localNames(c,api,current,zone,real,sub)
    local a=aliases
    local same=a and a.catalog==c and a.getMap==api.GetMapInfo and a.getArea==api.GetAreaInfo
    if same and not a.retry then return a end
    local clock=read(GetTime)
    local now=A.finite(clock) and clock or 0
    if same and now<a.retry and current==a.current and zone==a.zone and real==a.real and sub==a.sub then return a end
    if not same then
        a={catalog=c,getMap=api.GetMapInfo,getArea=api.GetAreaInfo,mapNames={},areaNames={},
            maps={},labels={},cities={},cityIDs={},outdoors={},subzones={},outdoorAmbient={},subzoneAmbient={}}
        aliases=a
    end
    a.current,a.zone,a.real,a.sub,a.retry=current,zone,real,sub,nil
    local function areaName(id)
        if not id or type(api.GetAreaInfo)~="function" then return end
        if a.areaNames[id] then return a.areaNames[id] end
        local name=label(read(api.GetAreaInfo,id))
        if name then a.areaNames[id]=name else a.retry=now+60 end
        return name
    end
    for id in pairs(c.maps or empty) do
        local name=a.mapNames[id] or mapInfo(api,id)
        local area=areaName((c.areaByMap or empty)[id])
        a.mapNames[id]=name
        a.labels[id]=name or area
        if not name and type(api.GetMapInfo)=="function" then a.retry=now+60 end
        remember(a.maps,name,id)
        remember(a.maps,area,id)
        if (c.cityMaps or empty)[id] or (not c.cityMaps and read(api.IsCityMap,id)==true) then
            a.cityIDs[id]=true
            remember(a.cities,name,id)
            remember(a.cities,area,id)
        end
    end
    local areaProfiles=c.ambientByArea or empty
    for id,temp in pairs(c.outdoorAreas or empty) do
        local name=areaName(id)
        remember(a.outdoors,name,temp)
        remember(a.outdoorAmbient,name,areaProfiles[id])
    end
    for mapID,areas in pairs(c.subzoneAreas or empty) do
        local names,profiles={},{}
        for id,temp in pairs(areas) do
            local name=areaName(id)
            remember(names,name,temp)
            remember(profiles,name,areaProfiles[id])
        end
        a.subzones[mapID],a.subzoneAmbient[mapID]=names,profiles
    end
    return a
end

local function knownMapID(c,a,name)
    return (c.zoneNames or empty)[name] or (c.cityNames or empty)[name] or a.maps[name]
end

local function outdoorName(c,a,name)
    if not name then return end
    local namedProfile=(c.ambientByName or empty)[name]
    local outdoor=degrees(c.outdoorNames,name)
    if outdoor then return outdoor,namedProfile end
    outdoor=degrees(a.outdoors,name)
    if outdoor then return outdoor,a.outdoorAmbient[name] or nil end
    local id=knownMapID(c,a,name)
    if not ((c.instanceNames or empty)[name] or (c.battlegroundMaps or empty)[id]) then
        return degrees(c.names,name) or degrees(c.maps,id),namedProfile or (c.ambientByMap or empty)[id]
    end
end

local function namedMap(c,a,zone,real)
    local city,cityName
    for _,name in ipairs({zone or false,real or false}) do
        local id=knownMapID(c,a,name)
        if id and not ((c.instanceNames or empty)[name] or (c.battlegroundMaps or empty)[id]) then
            if not a.cityIDs[id] then return id,name end
            if not city then city,cityName=id,name end
        end
    end
    return city,cityName
end

local function mapProfile(c,a,api,id)
    local visited,leaf={},nil
    for depth=1,12 do
        if not id or visited[id] then break end
        visited[id]=true
        local name,kind,parent=mapInfo(api,id)
        if depth==1 then leaf=name end
        -- Forever UIMapType values 0..2 are Cosmic, World and Continent.
        if kind and kind<3 then break end
        local temp=degrees(c.maps,id)
        local source=depth==1 and "map" or "parent"
        if temp then return temp,name or a.labels[id],source,id,leaf,(c.ambientByMap or empty)[id] end
        local profile
        temp,profile=outdoorName(c,a,name)
        if temp then
            local anchor=knownMapID(c,a,name)
            return temp,name,depth==1 and "name" or "parent",anchor,leaf,profile
        end
        id=parent
    end
    return nil,nil,nil,nil,leaf
end

local function cityAt(c,a,anchor,name)
    local id=(c.cityNames or empty)[name] or a.cities[name]
    if id then
        local exterior=(c.cityOutdoors or empty)[id]
        if not exterior or not anchor or anchor==exterior then
            return degrees(c.maps,id),(c.ambientByMap or empty)[id]
        end
    end
end

local function matchingLabel(c,a,anchor,temp,name)
    if not name then return end
    local id=knownMapID(c,a,name)
    if (id and id==anchor) or (not id and degrees(c.names,name)==temp) then return name end
end

local function instanceInfo()
    local inside,gate
    if type(IsInInstance)=="function" then
        local ok,value,kind=pcall(IsInInstance)
        if ok and public(value) and type(value)=="boolean" then inside,gate=value,label(kind) end
    end
    if type(GetInstanceInfo)~="function" then return inside end
    local ok,name,kind,_,_,_,_,_,id=pcall(GetInstanceInfo)
    if not ok then return inside end
    kind=label(kind)
    if kind then
        local isInstanceType=kind~="none"
        if inside~=nil and (inside~=isInstanceType or (gate and gate~=kind)) then return inside,nil,nil,true end
        inside=isInstanceType
    end
    return inside,label(name),locationID(id)
end

local function instanceByName(c,name)
    if not name or (c.instanceNames and not c.instanceNames[name]) then return end
    local id=(c.instanceNames or empty)[name]
    return degrees(c.instances,id) or degrees(c.names,name),
        (c.ambientByInstance or empty)[id] or (c.ambientByName or empty)[name]
end

local function insideProfile(c,api,instance,id)
    local place=instance or (id and label(read(GetRealZoneText,id)))
    local temp,profile=instanceByName(c,place)
    if temp then return temp,place,"name",profile end
    local current=locationID(read(api.GetBestMapForUnit,"player"))
    if not id and (c.battlegroundMaps or empty)[current] then
        local name=mapInfo(api,current) or label(read(api.GetAreaInfo,(c.areaByMap or empty)[current]))
        if not place or place==name then
            return degrees(c.maps,current),place or name,"map",(c.ambientByMap or empty)[current]
        end
    end
    if place then return nil,place,nil,nil end
    -- An unprofiled instance can keep reporting the outside UI map.
    local real,zone=label(read(GetRealZoneText)),label(read(GetZoneText))
    for _,name in ipairs({real or false,zone or false}) do
        temp,profile=instanceByName(c,name)
        if temp then return temp,name,"name",profile end
    end
    if real and real==zone then
        local a=localNames(c,api,current,zone,real)
        local uiMapID=knownMapID(c,a,real)
        local physicalID=(c.battlegroundMaps or empty)[uiMapID]
        temp=degrees(c.instances,physicalID)
        if temp then return temp,real,"name",(c.ambientByInstance or empty)[physicalID] end
        if not outdoorName(c,a,real) then return nil,real,nil,nil end
    end
    return nil,nil,nil,nil
end

-- Returns model Celsius, a localized place, matching evidence, and a shared
-- {humidity, sand} profile in [0,1]. An unknown place has no ambient profile.
-- map/parent identify UI maps, instance/world identify physical maps, and
-- name is an exact localized label. Missing profiles return nil Celsius and source.
function A.readZoneClimate()
    local c=A.climateCatalog or empty
    local api=public(C_Map) and type(C_Map)=="table" and C_Map or empty
    local inside,instance,id,conflict=instanceInfo()
    if inside~=nil then
        local instanceTemp=inside and degrees(c.instances,id)
        local physicalTemp=instanceTemp or degrees(c.worldMaps,id)
        if physicalTemp then
            local profiles=instanceTemp and (c.ambientByInstance or empty) or (c.ambientByWorld or empty)
            return physicalTemp,instance or label(read(GetRealZoneText,id)),
                instanceTemp and "instance" or "world",profiles[id]
        end
        if inside then
            if conflict then return nil,nil,nil,nil end
            return insideProfile(c,api,instance,id)
        end
    end
    local current=locationID(read(api.GetBestMapForUnit,"player"))
    local zone=label(read(GetZoneText))
    local real=label(read(GetRealZoneText))
    local sub=label(read(GetSubZoneText))
    if not (current or zone or real or sub) then return nil,nil,nil,nil end
    local a=localNames(c,api,current,zone,real,sub)
    local temp,place,source,anchor,leaf,profile=mapProfile(c,a,api,current)
    -- If the UI map drops out, an exact zone label can still identify the
    -- exterior that a capital or named landmark belongs to.
    if not temp then
        anchor,place=namedMap(c,a,zone,real)
        temp,source=degrees(c.maps,anchor),"name"
        profile=(c.ambientByMap or empty)[anchor]
    end
    if temp and not place then
        place=matchingLabel(c,a,anchor,temp,zone) or matchingLabel(c,a,anchor,temp,real) or matchingLabel(c,a,anchor,temp,sub)
    end
    if temp and a.cityIDs[anchor] then return temp,place,source,profile end
    -- A district can report the city while the world map still shows its exterior.
    for _,name in ipairs({sub or false,zone or false,real or false}) do
        local city,cityProfile=cityAt(c,a,anchor,name)
        if city then return city,name,"name",cityProfile end
    end
    -- Standalone landmarks only supersede an identified zone in their
    -- documented surroundings, whether reported as zone or subzone text.
    for _,name in ipairs({sub or false,zone or false,real or false}) do
        local localTemp=degrees((c.subzones or empty)[anchor],name)
        if localTemp then return localTemp,name,"name",(c.ambientByName or empty)[name] end
        localTemp=degrees(a.subzones[anchor],name)
        if localTemp then return localTemp,name,"name",a.subzoneAmbient[anchor][name] or nil end
    end
    if temp then return temp,place,source,profile end
    for _,name in ipairs({zone or false,real or false}) do
        local named,namedProfile=outdoorName(c,a,name)
        if named then return named,name,"name",namedProfile end
    end
    return nil,zone or real or leaf or sub,nil,nil
end
