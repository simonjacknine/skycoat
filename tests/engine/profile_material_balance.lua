local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
C.run(.5)
local function advance(s,kind,level,air,seconds)
    for i=1,seconds*10 do A.advanceWeather(s,720,kind,level,1,.1,true,air) end
end
for level=1,3 do
    local bare,full=A.newWeatherState(6257),A.newWeatherState(6257)
    bare.surfaceC,full.surfaceC,full.ice=-12,-12,1
    advance(bare,"rain",level,-12,2)
    advance(full,"rain",level,-12,2)
    assert(bare.ice>0 and bare.ice<1 and full.ice==1 and bare.wet==full.wet)
    advance(bare,"clear",nil,-12,5)
    advance(full,"clear",nil,-12,5)
    assert(bare.wet==full.wet and bare.ice<1)
    local s=A.newWeatherState(6257)
    advance(s,"rain",level,-12,60)
    assert(s.ice==1 and s.wet>.12)
    local asleep=A.restoreWeatherState(A.saveWeatherState(s),6257)
    A.advanceWeather(asleep,720,"rain",level,1,90,true,-12)
    advance(s,"rain",level,-12,90)
    assert(math.abs(asleep.wet-s.wet)<.001 and asleep.ice==s.ice,"fresh rain froze retroactively")
    advance(s,"clear",nil,-12,15)
    assert(s.wet<.12 and s.ice==1,"full glaze blocked freezing at level "..level)
    advance(s,"clear",nil,-12,60)
    assert(s.wet==0 and s.thawFilm==0 and s.melt==0)
end
local s=A.newWeatherState(123)
s.ice,s.thawFilm,s.wet,s.surfaceC=1,.7,.5,-12
advance(s,"clear",nil,-12,60)
assert(s.ice==1 and s.thawFilm==0 and s.wet==0,"both films must drain even at saturation")

-- An absent class may not leave its last mass in an otherwise dry world.
local function warmRun(hide)
    local world=A.newWeatherState(6257)
    advance(world,"snow",3,-12,8)
    assert(world.icicle>0)
    world.surfaceC=20 -- compare identical initial mass from the first warm step
    if hide then A.setProfileClassEnabled("icicle",false) end
    advance(world,"indoors",nil,20,10)
    local mass,film=world.icicle,world.thawFilm
    advance(world,"indoors",nil,20,290)
    A.setProfileClassEnabled("icicle",true)
    advance(world,"indoors",nil,20,1)
    assert(world.icicle==0 and world.thawFilm==0 and world.melt==0,"hidden icicle survived heat")
    return mass,film
end
local seen,film=warmRun(false)
local hidden,other=warmRun(true)
assert(seen==hidden and other==film,"icicle water budget depends on a visible slot")
