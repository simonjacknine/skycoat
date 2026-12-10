local C=dofile("tests/client.lua")
SkycoatDB={effekt=3}
SkycoatSurface={seed=12345,legacySnow=0.8}
C.weather={type=2,intensity=53}
local A=C.load()
dofile("tests/material_profile_fixture.lua")(A)
C.run(13)
C.event("WEATHER_CHANGED")
assert(SkycoatDB.effekt==3 and A.runtime.real.snow>0)
C.command("demo")
C.run(3)
C.event("PLAYER_LOGOUT")
local pack=SkycoatSurface.world
assert(pack.kind=="snow" and pack.snow>0)
local restored=A.restoreWeatherState(pack,33)
assert(restored.kind=="snow" and restored.seed==A.runtime.real.seed and restored.snow==pack.snow)

-- Reload in a fresh client with the character's saved variables as the only link.
local D=dofile("tests/client.lua")
D.weather=C.weather
local B=D.load()
assert(B.runtime.real.seed==pack.seed and B.runtime.real.snow==restored.snow)
D.command("test day rain heavy")
D.event("PLAYER_LOGOUT")
assert(SkycoatSurface.world.kind=="snow")
-- 0.18.4 stored material in ten site slots per family. Their first value
-- was mass and the fourth value of a wet slot was bonded ice.
local old={seed=181,kind="snow",episode=3,age=29,surfaceC=-7,sites={}}
for _,family in ipairs({"snow","wet","frost","dust"}) do
    local bank={}
    for i=1,10 do bank[i]={0,100+i,"top"} end
    old.sites[family]=bank
end
old.sites.snow[1][1]=.7
old.sites.frost[2][1]=.4
old.sites.dust[3][1]=.2
old.sites.wet[4][4]=.3
SkycoatSurface={world=old}
local E=dofile("tests/client.lua")
E.weather={type=2}
local migrated=E.load().runtime.real
local function near(a,b) return math.abs(a-b)<1e-8 end
assert(migrated.seed==181 and migrated.episode==3 and migrated.age==29)
assert(near(migrated.snow,.07) and near(migrated.frost,.04)
    and near(migrated.dust,.02) and near(migrated.ice,.03))
E.event("PLAYER_LOGOUT")
assert(not SkycoatSurface.world.sites and near(SkycoatSurface.world.snow,.07))
print("Legacy character deposits migrate. Live material survives preview and client reload.")
