local A={}
for _,name in ipairs({"Live","Scene","Model","ContourModel","Runoff"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end

local function run(s,seconds,air,kind,level,minute)
    for i=1,math.floor(seconds*10+.5) do
        A.advance(s,minute or 1380,kind or "clear",level,1,.1,nil,air)
    end
end

local function clearAir(celsius)
    local s=A.newState(413)
    run(s,30,celsius)
    return s
end

local slight,deep,warm=clearAir(-1),clearAir(-14),clearAir(18)
assert(slight.frost>0 and deep.frost>2*slight.frost and warm.frost==0,
    "clear dry air should grow successively more hoarfrost below zero")
for _,s in ipairs({slight,deep,warm}) do
    assert(s.rain==0 and s.wet==0 and s.ice==0 and s.snow==0 and s.fall==0)
end

local morning,forgeMorning=A.newState(413),A.newState(413)
run(morning,60,12,"clear",nil,390)
run(forgeMorning,60,40,"clear",nil,390)
assert(morning.wet>.01 and forgeMorning.wet<.1*morning.wet,
    "morning dew can collect on cool metal while a hot forge lip stays dry")

local function residue()
    local s=A.newState(413)
    local film,glaze=s.sites.wet[1],s.sites.wet[2]
    film.mass,film.shape,film.zone=.8,101,"top"
    glaze.ice,glaze.shape,glaze.zone=.8,102,"edges"
    s.sites.snow[3].mass,s.sites.snow[3].shape=.8,103
    s.sites.frost[4].mass,s.sites.frost[4].shape=.8,104
    return s
end

local temperate,forge=residue(),residue()
run(temperate,15,16)
run(forge,15,40)
assert(forge.sites.wet[1].mass<.65*temperate.sites.wet[1].mass,
    "at night a forge must evaporate a film much faster than a temperate zone")
assert(forge.sites.snow[3].mass<.65*temperate.sites.snow[3].mass
    and forge.sites.frost[4].mass<.65*temperate.sites.frost[4].mass
    and forge.sites.wet[2].ice<.65*temperate.sites.wet[2].ice,
    "forge heat must accelerate snow, rime and glaze melting without daylight")
assert(forge.sites.wet[2].mass>0 and forge.sites.wet[2].shape==102
    and forge.sites.wet[3].mass>0 and forge.sites.wet[3].shape==103 and forge.sites.wet[3].zone=="top")

for _,celsius in ipairs({-.01,0,.01}) do
    local s=residue()
    run(s,.1,celsius,"clear",nil,780)
    assert(s.sites.snow[3].mass>.7995 and s.sites.wet[2].ice>.7995 and s.sites.wet[1].mass>.7995,
        "a fraction of a degree around freezing must not cause a jump in phase or drying rate")
end

local function basin(celsius,seconds)
    local s=residue()
    A.restoreRunoff(s) -- previous saves carry their real films into the runoff basins
    local c=s.runoff.actionbar[1]
    c.feed=.04
    c.packets[1]={p=.05,snow=0,water=.12,ice=0,serial=1,shape=81}
    run(s,seconds,celsius)
    return s
end

local nearZero,hardFreeze=basin(-1,1),basin(-18,1)
for _,s in ipairs({nearZero,hardFreeze}) do
    local film=s.sites.wet[1]
    local c=s.runoff.actionbar[1]
    assert(film.ice>0 and math.abs(film.mass+film.ice-.8)<1e-10 and film.shape==101 and film.zone=="top")
    assert(c.glaze>0 and math.abs(c.pool+c.glaze-.384)<1e-10 and c.poolSeed==101,
        "puddles should start freezing in place even one degree below zero")
    assert(c.headIce>0 and c.packets[1].ice>0 and c.packets[1].shape==81,
        "a cold entrance film and a travelling bead should each retain their own ice")
end
assert(hardFreeze.sites.wet[1].ice>2*nearZero.sites.wet[1].ice
    and hardFreeze.runoff.actionbar[1].glaze>2*nearZero.runoff.actionbar[1].glaze)

local mildPool,hotPool=basin(16,18).runoff.minimap,basin(40,18).runoff.minimap
assert(hotPool[1].pool<.65*mildPool[1].pool and hotPool[2].glaze<.65*mildPool[2].glaze,
    "night-time forge heat must also dry basins and thaw their existing ice")

local snowy,hotSnow=A.newState(413),A.newState(413)
run(snowy,30,-12,"snow",2)
run(hotSnow,30,40,"snow",2)
assert(hotSnow.fall==snowy.fall and hotSnow.wind==snowy.wind and hotSnow.mist==snowy.mist and hotSnow.rain==0)
assert(hotSnow.snow<.03*snowy.snow and hotSnow.wet>.04 and hotSnow.ice==0 and hotSnow.frost==0,
    "reported flakes must melt on a hot rim and reach the film as water")
local snowyCorner,hotCorner=snowy.runoff.actionbar[2],hotSnow.runoff.actionbar[2]
assert(hotCorner.bank<.03*snowyCorner.bank and hotCorner.pool>.04 and hotCorner.glaze==0,
    "fresh snow hitting a hot shoulder must feed runoff instead of a stationary snowbank")
local coldRain,hotRain=A.newState(413),A.newState(413)
run(coldRain,20,-12,"rain",1)
run(hotRain,20,40,"rain",1)
assert(coldRain.rain==hotRain.rain and coldRain.fall==0 and hotRain.fall==0
    and coldRain.ice>.05 and hotRain.ice==0)

local carried=basin(-10,1)
local loaded=A.restoreState(A.saveState(carried),9)
local episode=carried.episode
local frozen=carried.sites.wet[1].ice
run(carried,.1,40)
run(loaded,.1,40)
assert(carried.sites.wet[1].ice>=frozen and carried.episode==episode and carried.sites.wet[1].shape==101,
    "crossing into a forge must first warm the existing cold surface without moving its water")
assert(loaded.sites.wet[1].ice==carried.sites.wet[1].ice and loaded.runoff.actionbar[1].glaze==carried.runoff.actionbar[1].glaze,
    "reloading in transit must preserve the temperature of the surface as well as its deposits")
run(carried,6,40)
run(loaded,6,40)
assert(loaded.surfaceC==carried.surfaceC and loaded.sites.wet[1].mass==carried.sites.wet[1].mass
    and loaded.runoff.actionbar[1].pool==carried.runoff.actionbar[1].pool)

for _,invalid in ipairs({math.huge,-math.huge,0/0}) do
    local old,unusable=A.newState(413),A.newState(413)
    run(old,8,nil,"snow",2)
    run(unusable,8,invalid,"snow",2)
    assert(unusable.surfaceC==nil and old.snow==unusable.snow and old.cold==unusable.cold)
end

for _,previous in ipairs({-18,42}) do
    local s=clearAir(previous)
    local initial,rime=s.surfaceC,s.frost
    run(s,3,"unlocated","unknown")
    assert(s.surfaceC and s.surfaceC/initial>.65 and s.surfaceC/initial<1,
        "a brief map outage must relax and retain the actual heat or chill already in the metal")
    assert(s.kind=="unknown" and s.snow==0 and s.rain==0 and s.fall==0 and s.frost<=rime,
        "loss of the zone must stop supplying dry-air rime and must not invent precipitation")
    local during=s.surfaceC
    local resumed=A.restoreState(A.saveState(s),3)
    run(resumed,1,"unlocated","unknown")
    run(s,1,"unlocated","unknown")
    assert(resumed.surfaceC==s.surfaceC and resumed.frost==s.frost)
    run(s,.1,-previous,"unknown")
    assert(s.surfaceC/during>.7,"the next known profile must resume at the remaining surface heat")
    run(resumed,120,"unlocated","unknown")
    assert(resumed.surfaceC==nil and resumed.cold==0,"a long outage must release the departed zone completely")
end
local fresh,weatherOnly=A.newState(413),A.newState(413)
run(fresh,12,"unlocated","snow",2)
run(weatherOnly,12,nil,"snow",2)
assert(fresh.surfaceC==nil and fresh.snow==weatherOnly.snow and fresh.cold==weatherOnly.cold)

print("Zone temperatures govern hoarfrost, melting, evaporation and phase-preserving runoff.")
