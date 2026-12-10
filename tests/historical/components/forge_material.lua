local A={}
for _,name in ipairs({"Live","Scene","Model","ContourModel","Runoff"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end

local function tick(s,temperature,dt)
    A.advance(s,1380,"clear",nil,1,dt or .1,nil,temperature)
end
local function settle(temperature)
    local s=A.newState(517)
    for i=1,400 do tick(s,temperature) end
    return s
end

local dry=settle(16)
tick(dry,42)
assert((dry.glow or 0)==0,"a hot air target must not instantly light a cool metal edge")
for i=1,200 do
    tick(dry,42)
    if dry.surfaceC<=32 then assert((dry.glow or 0)==0) end
    assert((dry.steam or 0)==0 and dry.rain==0 and dry.fall==0,"dry heat has no vapor source")
end
assert((dry.glow or 0)>.8,"a dry forge edge should glow once its metal is actually hot")
local hotGlow=dry.glow
tick(dry,"unlocated")
assert(dry.glow>0 and dry.glow<=hotGlow,"glow during a loading gap should follow stored heat")
for i=1,100 do tick(dry,-12) end
assert(dry.glow==0 and dry.steam==0,"the glow should recede as the frame cools")

local sunrise=settle(42)
for i=1,300 do A.advance(sunrise,390,"clear",nil,1,.1,nil,42) end
assert(sunrise.wet==0 and sunrise.steam==0 and sunrise.glow>.8,
    "morning light must not generate a perpetual dew plume on an already dry, hot surface")

for _,source in ipairs({"snow","frost","ice","film"}) do
    for _,temperature in ipairs({16,42}) do
        local s=settle(temperature)
        local wet=s.sites.wet[1]
        local site=(source=="ice" or source=="film") and wet or s.sites[source][1]
        local field=source=="ice" and "ice" or "mass"
        site[field],site.shape=.72,708
        if site==wet then site.zone="top" end
        tick(s,temperature)
        local loss=.72-site[field]
        assert(loss>0)
        if temperature==42 then
            assert((site.steam or 0)>.005 and s.steam>=site.steam,
                "isolated "..source.." must emit steam and contribute to the displayed level")
            assert(site.steamShape==708 and (site.steamZone=="top" or site.steamZone=="edges"))
            if source~="film" then
                assert(wet.mass>0 and wet.mass<loss*.62,
                    "part of the local solid loss must leave as vapor before it reaches the film")
            end
            for _,name in ipairs({"snow","frost","wet"}) do
                assert((s.sites[name][2].steam or 0)==0,"a different dry site must not emit a plume")
            end
        else
            assert((site.steam or 0)==0 and s.steam==0 and s.glow==0)
            if source=="ice" then assert(math.abs(wet.mass-loss)<1e-10) end
            if source=="snow" then assert(math.abs(wet.mass-.94*loss)<1e-10) end
        end
    end
end

local arriving=settle(-12)
arriving.sites.wet[1].ice,arriving.sites.wet[1].shape=.8,37
local steamFirst=false
for i=1,200 do
    tick(arriving,42)
    if arriving.surfaceC<23 then assert(arriving.steam==0) end
    if arriving.steam>.02 and arriving.glow==0 then steamFirst=true end
end
assert(steamFirst,"a heating, icy edge must have a visible steam stage before its glow")

local function catchment(s,source)
    A.restoreRunoff(s,nil)
    local c=s.runoff.actionbar[1]
    c.bankSeed,c.poolSeed=701,702
    if source=="packet" then
        c.packets[1]={snow=.04,water=.02,ice=.02,p=.31,shape=81,serial=1}
    else
        c[source]=.08
    end
    s.runoffActive=1
    return c
end
local function stored(c)
    local volume=c.bank+c.loose+c.headIce+c.feed+c.footSnow+c.pool+c.glaze+c.spill+c.outlet+c.drop
    for _,p in ipairs(c.packets) do volume=volume+p.water+p.ice+p.snow end
    return volume
end
for _,source in ipairs({"bank","headIce","feed","footSnow","glaze","pool","packet"}) do
    local s=settle(42)
    local c=catchment(s,source)
    tick(s,42)
    local head=(source=="bank" or source=="headIce" or source=="feed")
    local plume
    if source=="packet" then
        local p=c.packets[1]
        assert(p and p.p>.31 and p.shape==81)
        plume=p.steam
        assert((c.headSteam or 0)==0 and (c.footSteam or 0)==0)
    elseif head then
        plume=c.headSteam
        assert((c.footSteam or 0)==0)
    else
        plume=c.footSteam
        assert((c.headSteam or 0)==0)
    end
    assert((plume or 0)>.001 and s.steam>=plume,
        "only the occupied part of the catchment should emit vapor from "..source)
    assert(stored(c)<.08-.0003,"steam from "..source.." must debit actual local material")
    assert((s.sites.snow[1].steam or 0)==0 and (s.sites.wet[1].steam or 0)==0)
end

local s=settle(42)
local c=catchment(s,"packet")
c.headIce,c.footSnow=.15,.12
s.sites.snow[1].mass,s.sites.snow[1].shape=.4,704
tick(s,42)
local snapshot=A.saveState(s)
local copy=A.restoreState(snapshot,9)
local original,restored=s.sites.snow[1],copy.sites.snow[1]
local copiedCorner=copy.runoff.actionbar[1]
assert(copiedCorner.headSteam==c.headSteam and copiedCorner.footSteam==c.footSteam
    and copiedCorner.packets[1].steam==c.packets[1].steam and original.steam==restored.steam
    and restored.steamShape==704 and restored.steamZone=="top" and copy.steam==s.steam and copy.glow==s.glow,
    "reload must preserve the plume at each occupied location as well as the actual glow")
for i=1,20 do tick(s,"unlocated"); tick(copy,"unlocated") end
assert(copy.steam==s.steam and copy.glow==s.glow and restored.mass==original.mass
    and copiedCorner.headSteam==c.headSteam and copiedCorner.footSteam==c.footSteam)

local tail=settle(42)
local film=tail.sites.wet[1]
film.mass,film.shape,film.zone=.00105,709,"top"
for i=1,8 do tick(tail,42) end
assert(film.mass==0 and (film.steam or 0)>0 and film.steamShape==709 and film.steamZone=="top",
    "an evaporated deposit must retain its own footprint throughout the short visible tail")
for i=1,70 do tick(tail,42) end
assert(tail.steam==0 and (film.steam or 0)==0 and not film.steamShape and tail.glow>.8)

local routeOnly=settle(42)
local heatingCorner=catchment(routeOnly,"footSnow")
A.advanceRunoff(routeOnly,.1,0)
assert(routeOnly.steam>0 and routeOnly.steam==heatingCorner.footSteam,
    "advancing only the runoff must still report the strongest real plume")
for i=1,1300 do A.advanceRunoff(routeOnly,.1,0) end
assert(routeOnly.steam==0 and not heatingCorner.footSteam)

print("Actual metal heat, mass-sourced local vapor, moving runoff, persistence and delayed glow passed.")
