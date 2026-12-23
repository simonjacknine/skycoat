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

local function mapFields(fetchMap,id)
    local info=fetchMap(id)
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

-- Keep the published result separate from the lookup in progress. Reuse
-- three tables so even a cache hit needs no new allocation.
local last,query,location={},{},{}
local function samePlace(a,b)
    return a.catalog==b.catalog and a.api==b.api and a.getMap==b.getMap and a.getArea==b.getArea
        and a.wing==b.wing and a.inside==b.inside and a.id==b.id and a.instance==b.instance and a.conflict==b.conflict
        and a.map==b.map and a.zone==b.zone and a.real==b.real and a.sub==b.sub
        and a.indoors==b.indoors and a.site==b.site
end

-- Retain successful translations and back off for persistently absent labels.
local aliases
local function areaName(a,api,id)
    if not id or type(api.GetAreaInfo)~="function" then return end
    if a.areaNames[id] then return a.areaNames[id] end
    local name=label(read(api.GetAreaInfo,id))
    if name then a.areaNames[id]=name else a.missing=true end
    return name
end
local function rememberMap(a,c,name,id)
    if not name then return end
    remember(a.maps,name,id)
    local prev=a.equivalentMaps[name]
    local profiles=c.ambientByMap or empty
    if (c.battlegroundMaps or empty)[id] or (prev and (c.maps[prev]~=c.maps[id] or profiles[prev]~=profiles[id])) then
        a.equivalentMaps[name]=false
    elseif prev==nil then a.equivalentMaps[name]=id end
end

-- Split map and area reads so a missing map name cannot keep consuming
-- the entire frame on every retry. Never publish a partial alias index.
local function readAliases(a,c,api,canContinue)
    local profiles=c.ambientByArea or empty
    while not canContinue or canContinue() do
        if a.stage=="maps" then
            local id=next(c.maps or empty,a.cursor)
            a.cursor=id
            if id then
                local name=a.mapNames[id] or mapInfo(api,id)
                a.mapNames[id]=name
                if not name and type(api.GetMapInfo)=="function" then a.missing=true end
                a.stage="mapArea"
            else a.stage="areas" end
        elseif a.stage=="mapArea" then
            local id=a.cursor
            local name,area=a.mapNames[id],areaName(a,api,(c.areaByMap or empty)[id])
            a.labels[id]=name or area
            rememberMap(a,c,name,id)
            rememberMap(a,c,area,id)
            if (c.cityMaps or empty)[id] or (not c.cityMaps and read(api.IsCityMap,id)==true) then
                a.cityIDs[id]=true
                remember(a.cities,name,id)
                remember(a.cities,area,id)
            end
            a.stage="maps"
        elseif a.stage=="areas" then
            local id,temp=next(c.outdoorAreas or empty,a.cursor)
            a.cursor=id
            if id then
                local name=areaName(a,api,id)
                remember(a.outdoors,name,temp)
                remember(a.outdoorAmbient,name,profiles[id])
            else a.stage="shelters" end
        elseif a.stage=="shelters" then
            local id,host=next(c.shelterAreas or empty,a.cursor)
            a.cursor=id
            if id then
                remember(a.shelters,areaName(a,api,id),host)
            else a.stage="subzones" end
        else
            if not a.areas then
                a.subMap,a.areas=next(c.subzoneAreas or empty,a.subMap)
                if not a.areas then
                    a.stage=nil
                    if a.missing then
                        local now=read(GetTime)
                        a.retry=(A.finite(now) and now or 0)+a.delay
                    end
                    return a
                end
                a.subzones[a.subMap]=a.subzones[a.subMap] or {}
                a.subzoneAmbient[a.subMap]=a.subzoneAmbient[a.subMap] or {}
            end
            local id,temp=next(a.areas,a.cursor)
            a.cursor=id
            if id then
                local name=areaName(a,api,id)
                remember(a.subzones[a.subMap],name,temp)
                remember(a.subzoneAmbient[a.subMap],name,profiles[id])
            else a.areas=nil end
        end
    end
end
local function localNames(c,api,current,zone,real,sub,canContinue)
    local a=aliases
    local same=a and a.catalog==c and a.api==api and a.getMap==api.GetMapInfo and a.getArea==api.GetAreaInfo
    if same and a.stage then return readAliases(a,c,api,canContinue) end
    if same and not a.retry then return a end
    local clock=read(GetTime)
    local now=A.finite(clock) and clock or 0
    local unchanged=same and current==a.current and zone==a.zone and real==a.real and sub==a.sub
    if unchanged and now<a.retry then return a end
    if not same then
        a={catalog=c,api=api,getMap=api.GetMapInfo,getArea=api.GetAreaInfo,mapNames={},areaNames={},
            maps={},equivalentMaps={},labels={},cities={},cityIDs={},outdoors={},shelters={},subzones={},outdoorAmbient={},subzoneAmbient={}}
        aliases=a
    end
    a.delay=unchanged and math.min(60,(a.delay or 1)*2) or 1
    a.current,a.zone,a.real,a.sub,a.retry=current,zone,real,sub,nil
    a.missing,a.stage=nil,"maps"
    return readAliases(a,c,api,canContinue)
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
        if not id and a.maps[name]==false then id=a.equivalentMaps[name] end
        return degrees(c.names,name) or degrees(c.maps,id),namedProfile or (c.ambientByMap or empty)[id]
    end
end

local function outdoorMapID(c,a,name)
    local id=knownMapID(c,a,name)
    if id and not ((c.instanceNames or empty)[name] or (c.battlegroundMaps or empty)[id]) then return id end
end

local function namedMap(c,a,zone,real)
    local first=outdoorMapID(c,a,zone)
    if first and not a.cityIDs[first] then return first,zone end
    local second=outdoorMapID(c,a,real)
    if second and not a.cityIDs[second] then return second,real end
    if first then return first,zone end
    return second,real
end

local function mapProfile(c,a,api,id,canContinue)
    local leaf=query.leaf
    if query.depth then id=query.nextID end
    for depth=query.depth or 1,12 do
        if not id then break end
        -- A battleground UI map can outlive the instance. Keep the map-only
        -- fallback during loading, but never override current outdoor evidence.
        if (c.battlegroundMaps or empty)[id] and (query.zone or query.real or query.instance or query.conflict) then break end
        for i=1,depth-1 do
            if query[i]==id then return nil,nil,nil,nil,leaf end
        end
        if canContinue and not canContinue() then
            query.depth,query.nextID,query.leaf=depth,id,leaf
            return nil,nil,nil,nil,nil,nil,true
        end
        query[depth]=id
        local name,kind,parent=mapInfo(api,id)
        if not kind or not name then query.incomplete=true end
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
        -- A local floor can stream its name before its parent. The outdoor
        -- text is provisional until this hierarchy can identify the climate.
        if not parent then query.incomplete=true end
        id=parent
    end
    return nil,nil,nil,nil,leaf
end

local function cityAt(c,a,anchor,name)
    local id=(c.cityNames or empty)[name] or a.cities[name]
    if id then
        local exterior=(c.cityOutdoors or empty)[id]
        if not exterior or not anchor or anchor==exterior then
            local t=degrees(c.maps,id)
            if t then return t,name,"name",(c.ambientByMap or empty)[id] end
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
    local ok,name,kind,_,_,_,_,_,id,_,dungeon=pcall(GetInstanceInfo)
    if not ok then return inside end
    kind=label(kind)
    if kind then
        local isInstanceType=kind~="none"
        if inside~=nil and (inside~=isInstanceType or (gate and gate~=kind)) then return inside,nil,nil,true end
        inside=isInstanceType
    end
    return inside,label(name),locationID(id),nil,locationID(dungeon)
end

-- Resolve only maps with a scoped profile. Cache the resulting wing, never
-- the raw player coordinates. Some clients withhold positions in instances.
local function instanceWing(c,id,instance,dungeon)
    local map=id or (c.instanceNames or empty)[instance]
    local wing=(c.instanceWings or empty)[map]
    if not wing then return end
    if id and type(UnitPosition)=="function" then
        local ok,x,y,_,world=pcall(UnitPosition,"player")
        if ok and locationID(world)==id and A.finite(x) and A.finite(y) and (x~=0 or y~=0) then
            return wing.contains(x,y) and wing or nil
        end
    end
    if wing.lfg[dungeon]~=nil then return wing.lfg[dungeon] and wing or nil end
    local site=label(read(GetSubZoneText))
    if not site or site==instance then site=label(read(GetMinimapZoneText)) end
    -- A specific current site wins over stale wing text during a portal change.
    if site and site~=instance and (c.instanceNames or empty)[site]~=map then
        return wing.labels[site] and wing or nil
    end
    if wing.labels[site] or wing.labels[instance] or wing.labels[label(read(GetZoneText))]
        or wing.labels[label(read(GetRealZoneText))] then return wing end
end

local function instanceByName(c,name,allowZoneAlias)
    if not name then return end
    local id=(c.instanceNames or empty)[name]
    if not id and allowZoneAlias and c.instancedZones then
        id=c.instancedZones[(c.zoneNames or empty)[name]]
    end
    if not id and c.instanceNames then return end
    return degrees(c.instances,id) or degrees(c.names,name),
        (c.ambientByInstance or empty)[id] or (c.ambientByName or empty)[name]
end

local function insideProfile(c,api,place,id,current,zone,real,canContinue)
    local temp,profile=instanceByName(c,place,not id)
    if temp then return temp,place,"name",profile end
    if not id and (c.battlegroundMaps or empty)[current] then
        if not query.bgRead then
            if canContinue and not canContinue() then return nil,nil,nil,nil,true end
            query.bgName=mapInfo(api,current)
            query.bgRead=true
        end
        if not query.bgName and not query.areaRead then
            if canContinue and not canContinue() then return nil,nil,nil,nil,true end
            query.bgName=label(read(api.GetAreaInfo,(c.areaByMap or empty)[current]))
            query.areaRead=true
        end
        local name=query.bgName
        if not place or place==name then
            return degrees(c.maps,current),place or name,"map",(c.ambientByMap or empty)[current]
        end
    end
    if place then return nil,place,nil,nil end
    -- An unprofiled instance can keep reporting the outside UI map.
    temp,profile=instanceByName(c,real)
    if temp then return temp,real,"name",profile end
    temp,profile=instanceByName(c,zone)
    if temp then return temp,zone,"name",profile end
    if real and real==zone then
        local a=localNames(c,api,current,zone,real,nil,canContinue)
        if not a then return nil,nil,nil,nil,true end
        local uiMapID=knownMapID(c,a,real)
        local physicalID=(c.battlegroundMaps or empty)[uiMapID]
        temp=degrees(c.instances,physicalID)
        if temp then return temp,real,"name",(c.ambientByInstance or empty)[physicalID] end
        if not outdoorName(c,a,real) then return nil,real,nil,nil end
    end
    return nil,nil,nil,nil
end

local function landmark(c,a,anchor,name)
    local temp=degrees((c.subzones or empty)[anchor],name)
    if temp then return temp,name,"name",(c.ambientByName or empty)[name] end
    temp=degrees(a.subzones[anchor],name)
    if temp then return temp,name,"name",a.subzoneAmbient[anchor][name] or nil end
end

local function resolveOutdoor(c,api,current,zone,real,sub,canContinue)
    if not (current or zone or real or sub) then return nil,nil,nil,nil end
    -- Keep the same translation index until this parent walk finishes,
    -- even if a retry deadline passes while the search is suspended.
    local a=query.depth and aliases or localNames(c,api,current,zone,real,sub,canContinue)
    if not a then return nil,nil,nil,nil,true end
    local temp,place,source,anchor,leaf,profile,pending=mapProfile(c,a,api,current,canContinue)
    if pending then return nil,nil,nil,nil,true end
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
    local city,name,how,ambient=cityAt(c,a,anchor,sub)
    if not city then city,name,how,ambient=cityAt(c,a,anchor,zone) end
    if not city then city,name,how,ambient=cityAt(c,a,anchor,real) end
    if city then return city,name,how,ambient end
    local localTemp,localName,localHow,localProfile=landmark(c,a,anchor,sub)
    if not localTemp then localTemp,localName,localHow,localProfile=landmark(c,a,anchor,zone) end
    if not localTemp then localTemp,localName,localHow,localProfile=landmark(c,a,anchor,real) end
    if localTemp then return localTemp,localName,localHow,localProfile end
    if temp then return temp,place,source,profile,nil,anchor,leaf end
    temp,profile=outdoorName(c,a,zone)
    if temp then return temp,zone,"name",profile end
    temp,profile=outdoorName(c,a,real)
    if temp then return temp,real,"name",profile end
    return nil,zone or real or leaf or sub,nil,nil
end

-- The minimap may show just the parent zone inside a tunnel. Prefer an
-- explicit subzone, especially when the minimap still shows the previous site.
local function indoorSite(sub,zone,real)
    if sub and sub~=zone and sub~=real then return sub end
    local mini=label(read(GetMinimapZoneText))
    if mini and mini~=zone and mini~=real then return mini end
    return label(read(GetAreaText)) or mini or sub
end

function A.invalidateZoneClimate()
    last.catalog,query.catalog=nil,nil
end

-- Numeric instance/world IDs can resolve without an exterior map or zone text.
-- Keep conflicting instance evidence and late-streaming names out of stable hits.
function A.readZoneClimate(canContinue,indoors)
    local c=A.climateCatalog or empty
    local api=public(C_Map) and type(C_Map)=="table" and
        not (issecrettable and issecrettable(C_Map)) and not (canaccesstable and not canaccesstable(C_Map)) and C_Map or empty
    local inside,instance,id,conflict,dungeon=instanceInfo()
    local instanceTemp=inside and degrees(c.instances,id)
    local physicalTemp=inside~=nil and (instanceTemp or degrees(c.worldMaps,id))
    local current,zone,real,sub,site
    if not physicalTemp then
        current=locationID(read(api.GetBestMapForUnit,"player"))
        zone=label(read(GetZoneText))
        real=label(read(GetRealZoneText))
    end
    if not instance and id and (physicalTemp or inside and not conflict) then instance=label(read(GetRealZoneText,id)) end
    if not physicalTemp and not inside then sub=label(read(GetSubZoneText)) end
    if indoors and (not physicalTemp or physicalTemp<0) then
        site=indoorSite(inside and label(read(GetSubZoneText)) or sub,zone or instance,real or instance)
    end
    local wing=inside and not conflict and instanceWing(c,id,instance or real or zone,dungeon)
    location.catalog,location.api,location.getMap,location.getArea=c,api,api.GetMapInfo,api.GetAreaInfo
    location.wing,location.inside,location.id,location.instance,location.conflict=wing,inside,id,instance,conflict
    location.map,location.zone,location.real,location.sub=current,zone,real,sub
    location.indoors,location.site=indoors,site
    local same=samePlace(last,location)
    if not samePlace(query,location) then
        query,location=location,query
        query.depth,query.leaf,query.incomplete=nil,nil,nil
        query.bgRead,query.areaRead,query.bgName=nil,nil,nil
    end
    if same and not (aliases and aliases.stage) then
        if not last.retry then return last.temp,last.place,last.source,last.profile end
        local now=read(GetTime)
        if A.finite(now) and now<last.retry then return last.temp,last.place,last.source,last.profile end
    end
    local temp,place,source,profile,pending,anchor,leaf
    if physicalTemp then
        temp,place,source=physicalTemp,instance,instanceTemp and "instance" or "world"
        profile=(instanceTemp and (c.ambientByInstance or empty) or (c.ambientByWorld or empty))[id]
    elseif inside and conflict then
        if canContinue and not canContinue() then return nil,nil,nil,nil,true end
        local name,kind=mapInfo(api,current)
        if kind==4 and name and name==real then
            temp,profile=instanceByName(c,name,true)
            if temp then place,source=name,"name" end
        end
    elseif inside then
        temp,place,source,profile,pending=insideProfile(c,api,instance,id,current,zone,real,canContinue)
    else
        temp,place,source,profile,pending,anchor,leaf=resolveOutdoor(c,api,current,zone,real,sub,canContinue)
    end
    if wing and temp then
        place,profile=wing.name,wing.profile
    end
    -- Require both an authoritative freezing zone and a matching local site.
    -- A city, a heated landmark or a different instance always wins.
    if indoors and temp and temp<0 then
        if inside then
            anchor=(c.battlegroundZones or empty)[id or (c.instanceNames or empty)[place]]
                or (source=="map" and current)
        end
        local name=(site~=place and site) or (leaf~=place and leaf) or (zone~=place and zone) or (real~=place and real)
        if anchor and name then
            local host=(c.shelterNames or empty)[name]
            if not host then
                -- Outdoor resolution already built this index. Physical maps
                -- normally skip it, so respect the same per-frame budget here.
                local a=aliases
                if inside then a=localNames(c,api,current,zone,real,site,canContinue) end
                if a then host=a.shelters[name] else pending=true end
            end
            if host==anchor then place,source=name,"shelter" end
        end
    end
    if pending then
        if same then return last.temp,last.place,last.source,last.profile,true end
        return nil,nil,nil,nil,true
    end
    last,query=query,last
    query.catalog=nil
    last.temp,last.place,last.source,last.profile=temp,place,source,profile
    last.retry=(not physicalTemp or anchor) and aliases and aliases.catalog==c and aliases.retry or nil
    if last.incomplete or not temp or not place then
        local now=read(GetTime)
        if A.finite(now) then last.retry=math.min(last.retry or math.huge,now+1) else last.catalog=nil end
    end
    return temp,place,source,profile
end
