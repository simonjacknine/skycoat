local function login(saved, combat)
    SkycoatDB=saved
    local C=dofile("tests/client.lua")
    C.combat=combat
    return C,C.load().runtime
end

local C,R=login({effectSetupComplete=true})
local db=SkycoatDB
local history=C.settings.opened
assert(#history==0 and not SkycoatOnboarding)
C.command("options")
local root=assert(history[1])
local profile=assert(C.settings.variables.SKYCOAT_effekt)
assert(#history==1 and root.name=="Skycoat" and root.registered and not root.parent)
assert(db.effekt==2 and profile.displayed==2 and db.effectSetupComplete)
C.command("test tag schnee mittel")
local simulation=R.sim
local options=profile.options()
for i,name in ipairs({"Subtle","Balanced","Immersive"}) do
    assert(options[i].value==i and options[i].name==name)
    C.settings.select("effekt",i)
    assert(db.effekt==i and profile.displayed==i and R.sim==simulation and R.manual.level==2)
end
for _,aliases in ipairs({{"gering","Balanced","immersiv"},{"leicht","mittel","stark"},{"1","2","3"}}) do
    for i,alias in ipairs(aliases) do
        C.command("effekt "..alias)
        assert(db.effekt==i and profile.displayed==i and R.sim==simulation and R.manual.level==2)
    end
end
C.settings.current=nil -- Closed through Blizzard's Settings window.
C.event("PLAYER_LOGIN"); C.event("PLAYER_ENTERING_WORLD")
assert(#history==1 and not C.settings.current)
C.command("options"); C.command("effect")
local button=assert(C.minimapButton)
assert(button:IsVisible()); button.scripts.OnClick(button,"LeftButton")
assert(#history==4 and history[2]==root and history[3]==root and history[4]==root)
C.settings.current=nil
C.combat=true; C.event("PLAYER_REGEN_DISABLED")
C.combat=false; C.event("PLAYER_REGEN_ENABLED")
assert(#history==4 and not C.settings.current, "ending combat must not repeat a completed opening")

C=login(db)
assert(#C.settings.opened==0 and SkycoatDB.effekt==3)
for i=1,3 do
    C=login({effekt=i,enabled=false,wischen=i==1,tracker=false})
    assert(#C.settings.opened==0 and not SkycoatOnboarding and SkycoatDB.effekt==i and SkycoatDB.effectSetupComplete)
    assert(not SkycoatDB.enabled and not SkycoatDB.tracker)
    assert(SkycoatDB.wischen==nil and not C.settings.variables.SKYCOAT_wischen,
        "retired account flag was preserved or registered")
    C.command("effekt"); assert(C.settings.current.registered and C.settings.variables.SKYCOAT_effekt.displayed==i)
end

C=login(nil,true)
assert(SkycoatDB.effekt==2 and not SkycoatDB.effectSetupComplete and #C.settings.opened==0)
C.command("optionen"); C.event("PLAYER_ENTERING_WORLD")
assert(#C.settings.opened==0)
C.combat=false; C.event("PLAYER_REGEN_ENABLED")
assert(not SkycoatDB.effectSetupComplete and #C.settings.opened==1 and not SkycoatOnboarding,
    "an explicit Settings request supersedes deferred setup without completing it")
C=login({effectSetupComplete=true},true)
C.command("effekt"); assert(#C.settings.opened==0)
C.combat=false; C.event("PLAYER_REGEN_ENABLED")
assert(#C.settings.opened==1 and SkycoatDB.effekt==2)

-- Setup is independent of Blizzard Settings, even if the category registers later.
SkycoatDB=nil
C=dofile("tests/client.lua")
local api=Settings; Settings=nil
C.load()
assert(SkycoatOnboarding:IsShown() and #C.settings.opened==0 and not SkycoatDB.effectSetupComplete)
C.command("options")
Settings=api; C.event("ADDON_LOADED","Blizzard_Settings_Shared")
C.event("PLAYER_ENTERING_WORLD")
assert(#C.settings.opened==1 and not SkycoatDB.effectSetupComplete and not SkycoatOnboarding:IsShown())

SkycoatDB=nil
C=dofile("tests/client.lua")
local open=Settings.OpenToCategory
Settings.OpenToCategory=function() end -- Native call can return without showing the requested page.
C.load()
C.command("options")
assert(not SettingsPanel:IsShown() and not SkycoatDB.effectSetupComplete)
Settings.OpenToCategory=open
C.event("PLAYER_ENTERING_WORLD"); C.event("PLAYER_ENTERING_WORLD")
assert(#C.settings.opened==1 and not SkycoatDB.effectSetupComplete and SettingsPanel:IsShown())
print("Profilwahl, Migration, Minimapzugang, Slash-Aliase und verzögertes Öffnen der Optionen geprüft.")
