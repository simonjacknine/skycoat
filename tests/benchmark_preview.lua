local C=dofile("tests/client.lua")
local settings=Settings
Settings=nil -- Blizzard Settings can load on demand, midway through a run.
SkycoatDB={effectSetupComplete=true,profileClasses={snow=false},profileRates={fast=7}}
local A=C.load()
local B=C.loadAddon("Skycoat_Benchmark")
GetTimePreciseSec=GetTime
local function start()
    B.start("snow",5,false)
    assert(B.running and A.runtime.mode=="test" and A.profileCadenceHz("fast")==15)
end
start()
Settings=settings
C.event("ADDON_LOADED","Blizzard_Settings_Shared")
C.command("status")
assert(B.running,"reading status must preserve the test")
local controls=C.settings.variables
assert(controls.SKYCOAT_class_snow:GetValue() and controls.SKYCOAT_hz_fast:GetValue()==15)
C.event("PLAYER_REGEN_ENABLED") -- refreshes the minimap button's settings reference.
B.stop()
assert(controls.SKYCOAT_effekt:GetValue()==SkycoatDB.effekt,
    "Settings loaded during a test retained the temporary snow scene")
assert(not controls.SKYCOAT_class_snow.displayed and controls.SKYCOAT_hz_fast.displayed==7,
    "the visible Settings controls did not restore account preferences")
GetCursorPosition=function() return 300,255 end
local icon=C.minimapButton
icon.scripts.OnDragStart(icon)
icon.scripts.OnDragStop(icon)
assert(SkycoatDB.minimapIconAngle,"dragging the minimap button saved its position in the expired preview")

-- A deliberate Settings change should target the restored scene. Cover both
-- a warm-up and a measured run, including the native proxy write path.
start()
Settings.OpenToCategory(controls.SKYCOAT_hz_fast.category:GetID())
C.settings.select("hz_fast",9)
assert(not B.running and SkycoatDB.profileRates.fast==9 and controls.SKYCOAT_hz_fast.displayed==9)
start()
C.run(10.2,60)
assert(B.snowVisible())
Settings.OpenToCategory(controls.SKYCOAT_class_rain.category:GetID())
C.settings.select("class_rain",false)
assert(not B.running and SkycoatDB.profileClasses.rain==false and A.runtime.mode=="live")
assert(B.history[#B.history].title:find("interrupted",1,true))
start()
C.command("simulation 130")
assert(not B.running and SkycoatDB.simulationSpeed==130 and A.runtime.simulationRate==1.3)

-- A missing texture phase can first be selected after warm-up (or a user may
-- hide the HUD). Both modes must flag the interrupted measurement.
for _,detail in ipairs({false,true}) do
    B.start("snow",5,detail)
    C.run(10.2,60)
    assert(B.snowVisible() and A.measureBenchmarkRoot)
    if detail then UIParent.alpha=0 else UIParent.visible=false end
    C.advance(.1)
    UIParent.visible,UIParent.alpha=true,1
    assert(not B.running and not A.measureBenchmarkRoot and B.history[#B.history].title:find("strip",1,true)
        and not B.history[#B.history].title:find("finished",1,true),
        "lost snow strip yielded a successful measurement")
end

-- Starting from an active preview between draws must preserve motion already
-- elapsed at the time the benchmark took over, including a paused model.
dofile("tests/material_profile_fixture.lua")(A)
C.command("test day rain heavy")
C.run(1,60)
C.command("simulation 0")
C.clock=C.clock+.3
local before=A.effectClock(GetTime())
start()
C.run(1,60)
B.stop()
assert(math.abs(before-A.effectClock(GetTime()))<.000001,
    "returning from the benchmark rewound the previous preview clock")
-- A report can be stopped between measurement setup and the next sampler tick.
B.start("snow",5,true)
C.run(10,60)
C.clock=C.clock+.001
B.stop()
local lines=table.concat(B.history[#B.history].lines,"\n")
assert(lines:find("Visible effect regions at start · 2",1,true)
    and lines:find("Visible effect regions · peak 2",1,true),"the visible peak omitted the first observation")
print("Snow preview restores clocks and Settings, preserves deliberate edits and rejects interrupted visibility.")
