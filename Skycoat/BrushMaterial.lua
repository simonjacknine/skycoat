local _, A = ...
local floor,min=math.floor,math.min
-- Brush owners are serialized numeric IDs. Preserve the original five
-- outer IDs (1–5) and inner IDs (6–10) when adding optional surfaces.
local owners={
    outer={minimap=1,tracker=2,player=3,target=4,actionbar=5,next=11,nextbar=13},
    inner={minimap=6,tracker=7,player=8,target=9,actionbar=10,next=12,nextbar=14},
}
owners.outer.xp=15
for i=2,8 do owners.outer["actionbar"..i]=14+i end
owners.outer.actioncapleft,owners.outer.actioncapright=23,24
local lastOwner=24
-- SavedVariables and the physical model enumerate every entry in the brush.
-- Keep the index outside that representation and release it with the brush.
local ownerMasks=setmetatable({},{__mode="k"})
local ownerBits={}
for id=1,lastOwner do ownerBits[id]=2^(id-1) end
local function withOwner(mask,id)
    local bit=ownerBits[id]
    if floor(mask/bit)%2==0 then return mask+bit end
    return mask
end
local banks={"phases","dust","condensation"}
local family={snow="snow",dust="sand",wet="water",condensation="water"}
local phases={snow=true,wet=true,glaze=true}
local corners={bank="snow",footSnow="snow",drift="sand",feed="water",pool="water",tipWater="water",outlet="water"}
-- A long action-bar rail has many more individual condensation patches
-- than the ten precipitation sites. Keep saved data and restore work bounded.
local maxFilmPatches=512

local function massAt(s,kind,index)
    if kind=="condensation" then return s.condensation or 0 end
    if kind=="glaze" then
        local site=s.sites.wet[index]
        return site and site.ice or 0
    end
    local bank=s.sites[kind]
    return bank and bank[index] and bank[index].mass or 0
end
local function owner(key,layer)
    return owners[layer] and owners[layer][key]
end
function A.hasBrushedSites(s,key,layer)
    local brush=s.brush
    local id=owner(key,layer)
    if type(brush)~="table" or not id then return false end
    local mask=ownerMasks[brush]
    if mask then return floor(mask/ownerBits[id])%2==1 end
    -- Unindexed legacy or caller-built tables can be edited in place.
    for _,kind in ipairs(banks) do
        local bank=brush[kind]
        if type(bank)=="table" then
            for _,cells in pairs(bank) do
                if type(cells)=="table" and cells[id]~=nil then return true end
            end
        end
    end
    return false
end
function A.brushedSite(s,key,layer,kind,index)
    local mass=massAt(s,kind,index)
    if not s.brush or (not family[kind] and kind~="glaze") then return mass end
    local bank=s.brush[phases[kind] and "phases" or kind]
    local cells=bank and bank[index]
    local localMass=cells and cells[owner(key,layer)]
    if localMass and phases[kind] then localMass=localMass[kind] end
    return localMass and min(mass,localMass) or mass
end

-- Only touched sites have local mass. All other layers continue to sample
-- their original shared site, including its shape and any bonded ice.
local function store(brush,kind,index,id,value)
    if not brush then
        brush={}
        ownerMasks[brush]=ownerBits[id]
    elseif ownerMasks[brush] then
        ownerMasks[brush]=withOwner(ownerMasks[brush],id)
    end
    local bank=brush[kind]
    if not bank then bank={}; brush[kind]=bank end
    local cells=bank[index]
    if not cells then cells={}; bank[index]=cells end
    cells[id]=value
    return brush
end
local function split(mass,force)
    if not A.finite(mass) or mass<=0 then return end
    local left=mass*(1-force)
    if left<mass then return left,mass-left end
end
local function removeFrom(container,field,force)
    local left,removed=split(container[field],force)
    if left then container[field]=left end
    return removed
end

-- Only the analytic rain film reuses a fixed collection of beads and pools.
-- Keep the original amount on the first hit so repeated strokes refill back
-- to the very same pose without priming or advancing anybody else's corner.
local function rememberLoopSource(s,source,field,full,packets)
    local pending=s.loopRefill
    if not pending then pending={}; s.loopRefill=pending end
    for _,entry in ipairs(pending) do
        if entry.source==source and entry.field==field then return end
    end
    pending[#pending+1]={source=source,field=field,full=full,packets=packets}
end
local function displaceSand(s,c,force,patch)
    local taken
    if patch then
        if patch~=1 and patch~=2 then return end
        taken=removeFrom(c.sandWet,patch,.28*force)
        if not taken then return end
        c.sandRim[patch]=c.sandRim[patch]*(1-.28*force)
    else
        local loose=c.drift-c.sandWet[1]-c.sandWet[2]
        local left
        left,taken=split(loose,force)
        if not taken then return end
        A.scaleSand(c,left/loose,1)
    end
    c.drift=math.max(c.sandWet[1]+c.sandWet[2],c.drift-taken)
    c.slipScar=min(c.slipScar,c.drift)
    s.drift=A.maxRunoffDrift(s)
    return "sand",taken
end
local function displaceCorner(s,c,kind,force,token)
    if kind=="packetSnow" or kind=="packetWater" then
        if not A.finite(token) then return end
        local field=kind=="packetSnow" and "snow" or "water"
        for i,b in ipairs(c.packets) do
            if b.serial==token then
                local before=b[field]
                local removed=removeFrom(b,field,force)
                if removed then
                    if field=="water" and b.sediment then b.sediment=b.sediment*(1-removed/(before+b.ice)) end
                    if field=="water" and s.loopRefill~=nil then
                        rememberLoopSource(s,b,field,before,c.packets)
                    elseif b.snow+b.water+b.ice==0 then table.remove(c.packets,i) end
                    return field,removed
                end
                return
            end
        end
    elseif kind=="drop" then
        if c.dropP>=1 or c.iceDrop then return end
        local material=c.solidDrop and "snow" or "water"
        local removed=removeFrom(c,"drop",force)
        if removed then
            if c.drop==0 then c.dropP,c.solidDrop,c.tipOrigin=1,false,nil end
            return material,removed
        end
    elseif kind=="drift" then
        return displaceSand(s,c,force,token)
    elseif corners[kind] then
        local before=c[kind]
        local removed=removeFrom(c,kind,force)
        if removed then
            if kind=="pool" then c.poolSediment=c.poolSediment*(1-removed/(before+c.glaze)) end
            if corners[kind]=="water" and s.loopRefill~=nil then rememberLoopSource(s,c,kind,before) end
            return corners[kind],removed
        end
    end
end

function A.displace(s,key,layer,kind,index,force,token)
    local id=owner(key,layer)
    if not id or not A.finite(index) or index~=floor(index) or index<1
        or not A.finite(force) or force<=0 or force>1 then return end
    if family[kind] then
        if index>(kind=="condensation" and maxFilmPatches or A.slots) then return end
        local left,removed=split(A.brushedSite(s,key,layer,kind,index),force)
        if left then
            if phases[kind] then
                local bank=s.brush and s.brush.phases
                local cell=bank and bank[index] and bank[index][id]
                if not cell then
                    local wet=s.sites.wet[index]
                    cell={snow=s.sites.snow[index].mass,wet=wet.mass,glaze=wet.ice or 0}
                    s.brush=store(s.brush,"phases",index,id,cell)
                end
                cell[kind]=left
                if kind=="wet" and s.loopRefill~=nil then
                    rememberLoopSource(s,cell,"wet",s.sites.wet[index].mass)
                end
            else
                s.brush=store(s.brush,kind,index,id,left)
            end
            return family[kind],removed
        end
    elseif layer=="outer" and index<=2 then
        local pair=s.runoff and s.runoff[key]
        local corner=pair and pair[index]
        if corner and token and (kind=="outlet" or kind=="tipWater" or kind=="drop") then
            corner=corner.iceBranches and corner.iceBranches[token]
        end
        if corner then return displaceCorner(s,corner,kind,force,token) end
    end
end

-- Integrate .62 * (1 - smoothstep((1 - cos(phase)) / 2)) from loopScene.
-- The sine terms are periodic, so a long seek costs as much as one frame.
local loopSpeed=2*math.pi/A.period.loop
local function periodicRain(t)
    local phase=loopSpeed*(t%A.period.loop)
    return (9*math.sin(phase)/16-math.sin(3*phase)/48)/loopSpeed
end
local function loopExposure(first,last)
    local span=last-first
    return math.max(0,min(.62*span,.62*(span*.5+periodicRain(last)-periodicRain(first))))
end
local function parcelExposure(entry,first,last,rain,motionFirst,motionLast)
    -- A struck traveller finishes its current pass. New water collects at
    -- the inlet and joins a later bead when its route phase next wraps to zero.
    local p=entry.source.p
    local launch=(floor(motionLast/A.period.loop+p)-p)*A.period.loop
    if motionLast<=motionFirst or launch<=motionFirst then
        entry.collected=(entry.collected or 0)+rain
        return 0
    end
    -- Route position uses effect time. Rain is integrated in material time.
    -- Both rates are constant across this sample, including after a slider change.
    local materialLaunch=first+(last-first)*(launch-motionFirst)/(motionLast-motionFirst)
    local after=loopExposure(materialLaunch,last)
    local available=(entry.collected or 0)+math.max(0,rain-after)
    entry.collected=after
    return available
end
local catchRate={feed=.15,pool=.075,water=.12}
function A.refillBrushLoop(s,t,dt,motionFirst,motionLast)
    if not A.finite(dt) or dt<=0 then return end
    local first=t-dt
    motionFirst,motionLast=motionFirst or first,motionLast or t
    local rain=loopExposure(first,t)
    local pending=s.loopRefill
    for i=#pending,1,-1 do
        local entry=pending[i]
        local source,field=entry.source,entry.field
        local added=entry.packets and parcelExposure(entry,first,t,rain,motionFirst,motionLast) or rain
        if added>0 then
            if field=="wet" then source.wet=A.approach(source.wet,entry.full,.28,added)
            else source[field]=min(entry.full,source[field]+catchRate[field]*added) end
            if source[field]>=entry.full then table.remove(pending,i) end
        end
    end
    if s.brush then A.cleanBrushedSites(s) end
    if #pending==0 then s.loopRefill=false end
end

function A.leaveBrushLoop(pending)
    -- Unfilled analytic parcels held their slots to preserve all other
    -- routes. A manual temperature/weather probe resumes real transport.
    for _,entry in ipairs(pending) do
        local b,packets=entry.source,entry.packets
        if packets and b.snow+b.water+b.ice==0 then
            for i,packet in ipairs(packets) do
                if packet==b then table.remove(packets,i); break end
            end
        end
    end
end

-- Drop a local override once the shared site is empty or fresh incoming
-- material has filled the patch. Dry residue retains even a partial stroke.
function A.cleanBrushedSites(s)
    local brush=s.brush
    local removed=false
    for kind,bank in pairs(brush) do
        for index,cells in pairs(bank) do
            if kind=="phases" then
                local snow,wet=s.sites.snow[index].mass,s.sites.wet[index]
                for id,cell in pairs(cells) do
                    cell.snow=min(snow,cell.snow)
                    cell.wet=min(wet.mass,cell.wet)
                    cell.glaze=min(wet.ice,cell.glaze)
                    if cell.snow==snow and cell.wet==wet.mass and cell.glaze==wet.ice then cells[id]=nil; removed=true end
                end
            else
                local raw=massAt(s,kind,index)
                for id,mass in pairs(cells) do
                    if mass>=raw then cells[id]=nil; removed=true end
                end
            end
            if not next(cells) then bank[index]=nil end
        end
        if not next(bank) then brush[kind]=nil end
    end
    if not next(brush) then
        s.brush=nil
        ownerMasks[brush]=nil
    elseif removed and ownerMasks[brush] then
        local mask=0
        for _,bank in pairs(brush) do
            for _,cells in pairs(bank) do
                for id in pairs(cells) do mask=withOwner(mask,id) end
            end
        end
        ownerMasks[brush]=mask
    end
end

-- Clone the same sparse representation for SavedVariables and manual mode.
-- Validate by enumerating legal sites and owners, even for malformed saves.
local function validMass(value,raw)
    return A.finite(value) and value>=0 and value<=raw and value or raw
end
local function copyCell(s,kind,index,value)
    if kind~="phases" then
        if A.finite(value) and value>=0 and value<massAt(s,kind,index) then return value end
    elseif type(value)=="table" then
        local snow,wet=s.sites.snow[index].mass,s.sites.wet[index]
        local cap=validMass(value.snow,snow)
        local film=validMass(value.wet,wet.mass)
        local ice=validMass(value.glaze,wet.ice)
        if cap<snow or film<wet.mass or ice<wet.ice then return {snow=cap,wet=film,glaze=ice} end
    end
end
function A.copyBrushedSites(s,data)
    if type(data)~="table" then return end
    local copy
    for _,kind in ipairs(banks) do
        local bank=data[kind]
        if type(bank)=="table" then
            local limit=kind=="condensation" and maxFilmPatches or A.slots
            for index=1,limit do
                local cells=bank[index]
                if type(cells)=="table" then
                    for id=1,lastOwner do
                        local value=copyCell(s,kind,index,cells[id])
                        if value then copy=store(copy,kind,index,id,value) end
                    end
                end
            end
        end
    end
    return copy
end
