local C=dofile("tests/client.lua")
SkycoatDB={effekt=3}
SkycoatSurface={seed=12345,legacySnow=0.8}
C.weather={type=1,intensity=53}
local A=C.load()
C.run(13)
assert(SkycoatDB.effekt==3 and A.runtime.real.wet>0)
C.command("demo"); C.run(3)
C.event("PLAYER_LOGOUT")
local pack=SkycoatSurface.world
assert(pack.kind=="rain" and pack.sites.wet[1][1]>0)
local restored=A.restoreState(pack,33)
assert(restored.kind=="rain" and restored.sites.wet[1].shape==A.runtime.real.sites.wet[1].shape)
local count=restored.episode
A.advance(restored,780,"rain",1,1,.1)
assert(restored.episode==count)
local old={seed=21,episode=1,kind="snow",sites={snow={[1]={math.huge,2}}}}
assert(A.restoreState(old,33).seed==33)
C.combat=true; C.event("PLAYER_REGEN_DISABLED")
assert(C.frames[1].scripts.OnUpdate)
C.event("ZONE_CHANGED_INDOORS"); C.advance(2)
C.combat=false; C.event("PLAYER_REGEN_ENABLED")
local surf=A.runtime.surfaces.tracker
assert(surf.frame:IsVisible())
ObjectiveTrackerFrame.Header.Background.forbidden=true; C.run(.3)
assert(not surf.active and not surf.frame:IsVisible())
print("Übernahme alter Einstellungen, Live-Spuren bei Reload, Sperren und Wiederanbindung geprüft.")
