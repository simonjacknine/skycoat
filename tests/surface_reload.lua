-- Simulate the character store left by the last build, including unfinished work.
local legacy={
    world={version=4,seed=181,kind="snow",episode=3,age=29,surfaceC=-7,
        snow=.9,frost=.8,ice=.7,wet=.6,icicle=1,icicleHold=10,iceplateStage="broken",coverSeed=123},
    pending={version=1,entries={{steps=78,dt=1.5,kind="snow",level=3,thermal=-7,minute=196}}},
}
SkycoatSurface=legacy
SkycoatDB={effekt=3,effectSpeed=150,simulationSpeed=100,tracker=false,
    profileClasses={rain=false},calibration={snow={10,30,50}},seed=6257}

local function start(reload,weather)
    local C=dofile("tests/client.lua")
    C.clock=reload and 17200 or 800
    C.weather=weather
    local A=C.loadAddon("Skycoat")
    A.readZoneClimate=function() return -12,"Dun Morogh","map" end
    dofile("tests/material_profile_fixture.lua")(A)
    -- Loading time and early weather signals cannot age the first visible frame.
    C.advance(12)
    C.event("PLAYER_LOGIN")
    C.event("WEATHER_CHANGED")
    C.advance(18)
    C.event("PLAYER_ENTERING_WORLD",not reload,reload)
    C.advance(0)
    local s=A.runtime.real
    assert(A.runtime.mode=="live" and not A.runtime.sim)
    assert(s.age==0 and s.episode==1 and not A.liveWorkPending(),"old weather or loading time was replayed")
    assert(A.effectClock(C.clock)==0,"animation inherited client uptime")
    for _,field in ipairs({"snow","fall","frost","ice","wet","rain","dust","blow","wind","charge",
        "mist","melt","thawFilm","cold","icicle","icicleBreaks"}) do
        assert(s[field]==0,"stale "..field)
    end
    assert(not s.coverSeed and not s.surfaceC and not s.icicleHold and not s.iceplateStage)
    assert(A.profileRenderer:isBound("minimap") and A.profileRenderer:visibleRegionCount("minimap")==0)
    assert(SkycoatDB.effekt==3 and SkycoatDB.effectSpeed==150 and not SkycoatDB.tracker)
    assert(not A.profileClassEnabled("rain") and SkycoatDB.seed==6257 and SkycoatDB.calibration.snow[3]==50)
    return C,A,s
end

local C,A,s=start(false,{type=2,intensity=53})
assert(s.kind=="snow" and A.runtime.live.level==3)
C.run(12)
assert(s.snow>0 and s.frost>0 and A.profileRenderer:visibleRegionCount("minimap")>0)
assert(math.abs(A.effectClock(C.clock)-18)<.00001)
local mass=s.snow
C.event("ZONE_CHANGED_NEW_AREA")
C.event("PLAYER_LEAVING_WORLD")
C.event("PLAYER_ENTERING_WORLD",false,false)
C.advance(0)
assert(A.runtime.real==s and s.snow>=mass,"ordinary world transfer reset the deposit")
C.command("demo")
C.run(1)
C.event("PLAYER_LOGOUT")
assert(SkycoatSurface==legacy and legacy.world.seed==181,"logout wrote to the retired character store")

-- A UI reload in the same storm starts clean and immediately begins to accumulate again.
C,A,s=start(true,{type=2,intensity=53})
C.run(1)
assert(s.age>0 and s.age<=1.001 and s.snow>0 and s.snow<mass)
C.clock=C.clock+120
C.event("WEATHER_CHANGED")
assert(A.liveWorkPending(),"test needs an unfinished live interval")
SkycoatSurface=nil
C.event("PLAYER_LOGOUT")
assert(SkycoatSurface==nil,"logout created a new character store")

-- A full relog in dry Dun Morogh should grow fresh rime only.
C,A,s=start(false,{type=0})
C.run(10)
assert(s.frost>0 and s.snow==0 and s.ice==0 and not A.liveWorkPending())
local toc=assert(io.open("Skycoat/Skycoat.toc"))
local text=toc:read("*a")
toc:close()
assert(not text:find("SkycoatSurface",1,true) and text:find("## SavedVariables: SkycoatDB",1,true))
print("Login and reload start bare, keep settings and discard old weather. Zone changes keep deposits.")
