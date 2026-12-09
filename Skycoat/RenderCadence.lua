local _,A=...
local min,max=math.min,math.max

-- A pass owns the lifetime of the regions it submits. Renderers use the same
-- plan for a native surface and its outer contour. Skipping a pass retains its
-- visible regions and the geometry used for brush and compass hit testing.
A.renderFamilies={inner={},edge={}}
local passes={}
local function register(key,class,channels,inner,edge)
    assert(not passes[key],"duplicate render pass")
    local definition={key=key,class=class,channels=channels}
    passes[key]=definition
    for layer,names in pairs({inner=inner,edge=edge}) do
        local families=A.renderFamilies[layer]
        for family in names:gmatch("%S+") do
            assert(not families[family],"duplicate rendered family")
            families[family]=definition
        end
    end
end
register("light","gentle","light wet","lights stars","lighttop lightbottom lightside stars")
register("metal","material","glow condensation brush","heatPatina heatHighlight condensate","heatRim heatContact condensate rimCondensate")
register("sites","material","snow snowPack frost wet ice dust melt light brush","snow wet glaze frost dust crust glints",
    "bank bridges snowlight snowFront rimSnow rimSnowFront water frozenBead waterlight waterFront ice rimeFront silt dustFront snowPocket snowPocketFront sandPocket sandPocketFront rainPocket rainPocketFront")
register("terrain","material","runoff snow snowPack frost wet ice drift brush","",
    "cornice driftGlint toe feed feedIce basin glaze frozenLipSnow frozenLipFront sandWashPool hoar lipRime sandDrift sandCrest sandToe sandWet sandDryRim sandBerm sandFurrowBase sandFurrowCrest sandFurrowWet sandFurrowRim")
register("pendant","material","icicle snowPack tipWater outlet","","icicle icicleTip lipWater")
register("vapor","gentle","steam","","headSteam footSteam icicleSteam")
register("siteVapor","gentle","siteSteam wet snow frost","","snowSteam frostSteam wetSteam")
register("frostShards","fast","frostShards","","frostShard")
register("haze","gentle","mist blow","haze","mist")
register("air","fast","fall rain melt blow wind","drops flakes grains",
    "flakes incoming rainOutlets drips sand sandStrike sandBounce sandRibbon sandCurl sandHop")
register("eddy","gentle","sandGust wind","","sandEddy")
register("transit","fast","packets ripples drop slipMass","","rill runnel pinnedIce sliding snowTrail passSteam sandWash poolRing poolRingNext fallingIce overflow sandSlide")
register("brush","fast","brush","","brushSpray")
register("flash","flash","charge kind","flash","flash")

A.renderIntervals={resting=false,material=.002,gentle=.2,fast=1/15}
-- A glint retains its underlying material's placement and lifetime. Only
-- opacity has a separate clock. Indexing one shared cycle avoids per-sprite
-- trigonometry and returns exactly to its initial value at the loop seam.
local shineWave={}
for i=0,127 do shineWave[i]=.87+.13*math.cos(2*math.pi*i/128) end
function A.shineStep(clock) return math.floor((clock%5)*51.2+.000001)%128 end
function A.shineAlpha(base,step,offset,scale,heat)
    if not step then return base end
    local wave=shineWave[(step+offset)%128]
    if heat then wave=.76+.24*wave end
    return math.floor(base*wave*scale+.5)/scale
end
local function hasReflection(edges,heatMoving)
    for _,edge in pairs(edges) do
        if edge.active then
            local groups=edge.visibleGroups
            if groups.stars or groups.snowlight or groups.waterlight or groups.driftGlint
                or heatMoving and (groups.heatRim or groups.heatContact) then return true end
        end
    end
    for _,surface in pairs(A.runtime.surfaces) do
        if surface.active and (surface.hasReflection or heatMoving and surface.heatHighlight.alpha>0) then return true end
    end
    return false
end
for _,id in ipairs({"stars","waterlight","snowlight","driftGlint","glints","heatHighlight","heatRim","heatContact"}) do
    for _,layer in pairs(A.renderFamilies) do
        local owner=layer[id]
        if owner then layer[id]={key=owner.key,class="gentle",channels=owner.channels,opacity="shimmer"} end
    end
end
function A.renderInterval(class,materialRate,effectRate,reduced)
    if class=="material" then return materialRate>0 and A.renderIntervals.material/materialRate or nil end
    if effectRate>0 and not reduced then return A.renderIntervals[class] or nil end
end

-- Only measured, visible catchments can request animation deadlines. A
-- dormant frozen packet and a complete pendant have no autonomous deadline.
local function movingCorners(s,edges,tier)
    if not s.runoff then return false end
    for key,layer in pairs(edges) do
        local corners=layer.active and s.runoff[key]
        if corners then
            for _,route in ipairs(layer.routes) do
                local c=corners[route.id]
                if c and (c.drop>0 or c.slipMass>.001 or c.ripples) then return true end
                if c then
                    if c.movingIcicles then
                        for i=1,min(tier,route.iceLanes)-1 do
                            local b=c.iceBranches[i]
                            if b and b.dropP<1 and b.drop>0 then return true end
                        end
                    end
                    for _,b in ipairs(c.packets) do
                        if b.snow+b.water>.017*(b.snow+b.water+b.ice) then return true end
                    end
                end
            end
        end
    end
    return false
end

local kinds={"snow","wet","dust","frost"}
-- All layers sample these same physical sites. Compare their complete
-- placement inputs once at the material deadline, even when local changes
-- cancel out in the aggregate snow/wet/dust channels.
local function sitesChanged(p,s,light)
    local cache=p.siteSamples
    if not cache then cache={}; p.siteSamples=cache end
    local pack=math.floor((s.snowPack or 0)*32+.5)
    local changed=cache.kind~=s.kind or cache.melt~=s.melt or cache.pack~=pack or cache.film~=s.film
        or cache.brush~=s.brush or s.brush~=nil or cache.sun~=light.sun or cache.dusk~=light.dusk
        or cache.moon~=light.moon or cache.x~=light.x or cache.y~=light.y or cache.seed~=s.seed
    cache.kind,cache.melt,cache.pack,cache.film,cache.brush=s.kind,s.melt,pack,s.film,s.brush
    cache.sun,cache.dusk,cache.moon,cache.x,cache.y,cache.seed=light.sun,light.dusk,light.moon,light.x,light.y,s.seed
    local n=0
    for _,kind in ipairs(kinds) do
        for _,site in ipairs(s.sites[kind]) do
            n=n+1
            local sample=cache[n]
            if not sample then sample={}; cache[n]=sample end
            local steaming=site.steam~=nil
            if sample.mass~=site.mass or sample.shape~=site.shape or sample.ice~=site.ice or sample.zone~=site.zone
                or sample.shed~=site.shedRemaining or sample.steaming~=steaming or sample.steamShape~=site.steamShape
                or sample.steamZone~=site.steamZone then
                sample.mass,sample.shape,sample.ice,sample.zone=site.mass,site.shape,site.ice,site.zone
                sample.shed,sample.steaming,sample.steamShape,sample.steamZone=site.shedRemaining,steaming,site.steamShape,site.steamZone
                changed=true
            end
        end
    end
    return changed
end

function A.planWeatherRender(p,s,edges,db,now,clock,materialRate,effectRate,sample,force,brush,lightChanging,loop)
    -- Sample activations at model publication, including transition-to-idle
    -- so the retiring family's last visible frame gets swept.
    force=force or p.state~=s or p.loop~=loop or clock<(p.clock or clock)
    local inspect=force or sample or p.brushing~=brush
    local wasAir,wasTransit,wasHaze,wasVapor,wasEddy=p.airborne,p.travel,p.mist,p.steam,p.sandEddy
    local wasSlide,hadShards=p.shed,p.shards
    local wasHeat=p.heatMoving
    if inspect then
        p.airborne=s.fall+s.rain+s.blow+s.melt>0 or (s.sandImpact or 0)>.012
        p.mist=s.mist>0
        p.steam=(s.steam or 0)>.0005
        p.sandEddy=(s.sandGust or 0)>.007
        local moon=A.runtime.light.moon or 0
        local glow=math.floor((s.glow or 0)*1024+.5)
        p.heatMoving=glow>=6 and (glow~=p.glow or s.wet+(s.steam or 0)>.004)
        p.glow=glow
        p.shining=hasReflection(edges,p.heatMoving) or force and (moon>.02 or s.wet+s.snow>.005 or p.heatMoving)
        p.travel=((s.runoffActive or 0)>0 or (s.drift or 0)>0 or loop) and movingCorners(s,edges,db.effekt or 2)
        p.shed=false
        if s.snow>0 then
            for _,site in ipairs(s.sites.snow) do
                if site.shedRemaining then p.shed=true; break end
            end
        end
    end
    local motion=effectRate>0 and not db.reduced
    p.shards=not db.reduced and s.frostShards~=nil
    local fast=motion and (p.airborne or p.travel or p.shed or p.shards or brush)
    p.shimmerActive=motion and p.shining
    -- Keep the last change until the gentle deadline, including the final
    -- sample of a light transition which settled between animation frames.
    p.lightPending=p.lightPending or lightChanging or p.litWet~=s.wet or p.litFilm~=s.film
        or p.litMist~=s.mist or p.litFall~=s.fall or p.litSeed~=s.seed
    local soft=motion and (p.mist or p.steam or p.sandEddy or p.lightPending or p.shining)
    -- The material deadline coalesces new model samples. An unchanged
    -- model needs no wake-up between two visible animation frames.
    p.materialPending=p.materialPending or sample
    local material=force or p.materialPending and now+.000001>=(p.materialAt or 0)
    local rapid=force or fast and now+.000001>=(p.fastAt or 0)
    local gentle=force or soft and now+.000001>=(p.softAt or 0)
    if material then
        p.materialAt=now+(materialRate>0 and A.renderIntervals.material/materialRate or .24)
        p.materialPending=false
    end
    if rapid or not fast then p.fastAt=now+(fast and A.renderIntervals.fast or 0) end
    if gentle or not soft then p.softAt=now+(soft and A.renderIntervals.gentle or 0) end
    p.light=force or p.lightPending and (gentle or not motion and material)
    if p.light then
        p.litWet,p.litFilm,p.litMist,p.litFall,p.litSeed=s.wet,s.film,s.mist,s.fall,s.seed
        p.lightPending=false
    end
    p.shimmer=force or gentle and p.shining or wasHeat~=p.heatMoving
    if p.shimmer then p.shineStep=not db.reduced and A.shineStep(clock) or nil end
    p.metal=material
    p.sites=material and sitesChanged(p,s,A.runtime.light) or force
    p.snowSlide=rapid and p.shed or p.shed~=wasSlide
    p.frostShards=force or p.shards~=hadShards or p.shards and (rapid or not motion and p.sites)
    p.terrain=material
    p.pendant=material or p.travel~=wasTransit
    p.vapor=force or p.steam~=wasVapor or gentle and p.steam or material and p.steam and not motion
    p.siteVapor=p.sites or p.vapor
    p.haze=force or p.mist~=wasHaze or p.mist and (gentle or not motion and material)
    p.air=force or p.airborne~=wasAir or p.airborne and (rapid or not motion and material)
    p.eddy=force or p.sandEddy~=wasEddy or p.sandEddy and (gentle or not motion and material)
    -- Moving parcels will pick up new material at the next flight sample.
    -- A parked parcel still needs its material pass to show freezing or thaw.
    p.transit=force or p.travel~=wasTransit or rapid and p.travel or material and not (motion and p.travel)
    p.brush=force or p.brushing~=brush or rapid and brush
    local flashAt
    local flashing=false
    if db.blitz and not db.reduced and s.kind=="storm" then
        if p.flashSeed~=s.seed then p.flashOffset=A.unit(s.seed,17)*13; p.flashSeed=s.seed end
        local phase=(clock+p.flashOffset)%11.3
        flashing=phase<.45
        if effectRate>0 then
            local boundary=flashing and min(.03,(.45-phase)/effectRate) or (11.3-phase)/effectRate
            flashAt=now+max(.00001,boundary)
        end
    end
    p.flash=force or flashing~=p.flashing or flashing and (p.flashCharge~=s.charge
        or effectRate>0 and now+.000001>=(p.flashAt or 0))
    if not flashing or p.flash then p.flashAt,p.flashCharge=flashAt,s.charge end
    p.state,p.loop,p.clock,p.flashing,p.brushing=s,loop,clock,flashing,brush
    p.nextDue=min(p.materialPending and p.materialAt or math.huge,fast and p.fastAt or math.huge,
        soft and p.softAt or math.huge,p.flashAt or math.huge)
    return material or p.light or p.shimmer or p.sites or p.snowSlide or p.frostShards or p.air or p.transit or p.brush or p.vapor or p.haze or p.eddy or p.flash
end
