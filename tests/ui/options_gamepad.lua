local C=dofile("tests/client.lua")
local gamepad=true
InputUtil={IsGamepadUIEnabled=function() return gamepad end}
SkycoatDB={effectSetupComplete=true,effekt=3}
local A=C.load()
C.loadAddon("Skycoat_Palettes")
local ui,R=C.settings,A.runtime
local page=ui.variables.SKYCOAT_mode.category
local keys={"mode","testTime","testWeather","testLevel"}
local function setting(key)
    return assert(ui.variables["SKYCOAT_"..key..(gamepad and "Pad" or "")],key)
end
local function checkPage()
    assert(ui.current==page and ui.visible[ui.variables.SKYCOAT_seedRandom])
    local count=0
    for _,row in ipairs(page.frame.initializers) do
        if row.widget and row.widget~="checkbox" then
            count=count+1
            assert(row.widget==(gamepad and "slider" or "dropdown"))
            assert(row.setting==setting(keys[count]))
            if gamepad then
                assert(row.options.step==1 and row.setting.displayed>=row.options.low
                    and row.setting.displayed<=row.options.high)
            end
        end
    end
    assert(count==4)
    for i=2,4 do assert(setting(keys[i]).parentControl==setting("mode")) end
    assert(setting("testLevel").watch==setting("testWeather"))
end
local function selectStep(key,value)
    local control=setting(key)
    assert(value>=control.options.low and value<=control.options.high)
    ui.select(key.."Pad",value)
end
local function label(key)
    local control=setting(key)
    return control.options.right(control.displayed)
end
local function switch(pad,event)
    gamepad=pad
    C.event(event or "INPUT_DEVICE_INTERFACE_TRANSITION")
    C.run(.2,30)
    checkPage()
end

Settings.OpenToCategory(page:GetID())
checkPage()
assert(label("mode")=="Live" and not setting("testTime").enabled())
assert(not C.loadRequests.Skycoat_Preview,"opening Demos must not load any scenes")
local work=C.observeProfiles(A)
selectStep("mode",2)
work.stop()
assert(C.loadRequests.Skycoat_Preview==1)
assert(work.updates==0 and work.assignments==0 and work.resolutions==0)
assert(label("mode")=="Manual test" and R.mode=="test")
assert(label("testTime")=="Dusk · 19:30" and label("testWeather")=="Rain" and label("testLevel")=="Moderate")
assert(setting("testTime").enabled() and setting("testWeather").enabled() and setting("testLevel").enabled())
C.run(.3,30)
for i,minute in ipairs({390,780,1170,1380}) do
    selectStep("testTime",i)
    assert(R.manual.minute==minute)
end
for i,kind in ipairs({"clear","snow","frost","rain","fog","wind","storm","sand","misc","unknown"}) do
    selectStep("testWeather",i)
    C.run(.1,30)
    checkPage()
    assert(R.manual.kind==kind and label("testWeather")==A.weatherNames[kind])
    assert(setting("testLevel").enabled()==A.weatherHasLevel(kind))
    if A.weatherHasLevel(kind) then
        for level=1,3 do
            selectStep("testLevel",level)
            assert(R.manual.level==level and label("testLevel")==A.levelNames[level])
        end
    else
        assert(label("testLevel")=="None" and R.manual.level==nil)
    end
end
C.command("test 19:37 rain 0%")
C.run(.2,30)
checkPage()
assert(label("testTime")=="19:37" and label("testLevel")=="None" and setting("testLevel").enabled())
C.command("time 19:38")
assert(label("testTime")=="19:38" and R.manual.power==0)
switch(false)
assert(setting("mode").displayed=="test" and setting("testTime").displayed==1178)
assert(setting("testWeather").displayed=="rain" and setting("testLevel").displayed==0)
switch(true,"GAME_PAD_ACTIVE_CHANGED")
assert(R.manual.minute==1178 and label("testTime")=="19:38")
selectStep("testLevel",1)
selectStep("testTime",4)
C.run(.2,30)
checkPage()
assert(R.manual.level==1 and R.manual.minute==1380 and R.manual.power==nil)
assert(setting("testTime").options.low==1 and setting("testLevel").options.low==1)
for i,mode in ipairs({"live","test","demo","lang","loop","kanten","material","schmelze","schmiede","klimawechsel","sandsturm"}) do
    selectStep("mode",i)
    assert(R.mode==mode and label("mode")==A.modeNames[mode])
    assert(setting("testTime").enabled()==(mode=="test"))
end
ui.select("seedRandom",true)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
gamepad=false
C.event("INPUT_DEVICE_INTERFACE_TRANSITION")
C.run(.2,30)
assert(ui.visible[ui.variables.SKYCOAT_modePad])
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.2,30)
checkPage()
assert(setting("mode").displayed=="sandsturm" and SkycoatDB.seedRandom)
ui.select("mode","test")
ui.select("testWeather","snow")
switch(true)
assert(label("testWeather")=="Snow" and label("mode")=="Manual test")

-- A manual time entered during the Ironforge chapter inherits Indoors.
C.command("seed 1729")
C.command("demo")
for t=0,A.preview.period.demo-1 do
    if select(2,A.preview.demoScene(t,1729))=="indoors" then R.scenePlay=t; break end
end
C.command("time 13:15")
C.run(.2,30)
checkPage()
assert(R.manual.kind=="indoors" and label("testWeather")=="Indoors")
assert(label("testTime")=="13:15" and not setting("testLevel").enabled())
selectStep("testWeather",4)
C.run(.2,30)
checkPage()
assert(label("testWeather")=="Rain" and setting("testLevel").enabled())
print("Demos switches all four choices between numeric gamepad sliders and desktop menus.")
