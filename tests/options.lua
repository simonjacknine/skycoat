local C=dofile("tests/client.lua")
local A=C.load()
local R,db=A.runtime,SkycoatDB
local ui=C.settings
local root=assert(ui.current)
local function setting(key) return assert(ui.variables["SKYCOAT_"..key],key) end
local function go(page) Settings.OpenToCategory(page:GetID()) end
local function displayed(key,value) assert(setting(key).displayed==value,key) end
local function on(page,keys)
    for _,key in ipairs(keys) do assert(setting(key).category==page,key) end
end
local modules=setting("tracker").category
local demos=setting("mode").category
assert(root.name=="Skycoat" and root.registered and not root.parent)
assert(modules.parent==root and demos.parent==root and demos~=modules)
local weather=setting("class_rain").category
assert(#ui.categories==4 and weather.parent==root and weather~=modules and weather~=demos)
on(root,{"enabled","effekt","effectSpeed","simulationSpeed","reduced","blitz","wischen","minimapIcon"})
on(modules,A.moduleKeys)
on(demos,{"mode","seedRandom","testTime","testWeather","testLevel"})

displayed("effectSpeed",100)
displayed("simulationSpeed",100)
local slider=setting("simulationSpeed")
assert(slider.widget=="slider" and slider.default==100 and slider.options.low==0 and slider.options.high==200 and slider.options.step==1)
assert(slider.options.right(37)=="37%")
ui.select("simulationSpeed",37)
for _,bad in ipairs({"-1","201","10.5","fast","70 extra"}) do
    C.command("simulation "..bad)
    assert(db.simulationSpeed==37)
end
C.command("simulation 100")
displayed("simulationSpeed",100)
C.command("test dusk snow heavy")
ui.select("effectSpeed",0)
local paused=R.play
C.run(1,60)
assert(R.play==paused)
C.command("speed 300")
displayed("effectSpeed",300)
C.run(1,60)
assert(math.abs(R.play-paused-3)<.21)
C.command("speed 301")
assert(db.effectSpeed==300)
C.command("speed 100")
C.command("live")
C.command("speed 0")
local liveFlow,clock=R.real.flow,A.effectClock(GetTime())
C.run(2,60)
assert(R.real.flow==liveFlow and A.effectClock(GetTime())==clock)
C.command("speed 300")
C.run(1,60)
assert(R.real.flow~=liveFlow and math.abs(A.effectClock(GetTime())-clock-3)<.001)
C.command("speed 100")
ui.select("enabled",false); assert(not db.enabled and not R.edges.tracker.active)
C.command("an"); displayed("enabled",true); assert(R.edges.tracker.active)
for _,pair in ipairs({{"reduced","bewegung normal"},{"blitz","blitz aus"},{"wischen","wischen aus"}}) do
    ui.select(pair[1],true); assert(db[pair[1]])
    C.command(pair[2]); displayed(pair[1],false)
end
ui.select("minimapIcon",false); assert(not C.minimapButton:IsVisible() and db.minimap)
ui.select("minimapIcon",true); assert(C.minimapButton:IsVisible())
go(modules)
for _,key in ipairs(A.moduleKeys) do
    ui.select(key,false); assert(not db[key] and not (R.edges[key] and R.edges[key].active) and not A.profileRenderer:isBound(key))
    if key=="minimap" then assert(C.minimapButton:IsVisible()) end
    if key=="next" then displayed("nextbar",false) end
    C.command("modul "..key.." an"); displayed(key,true)
    if key=="next" then displayed("nextbar",true) end
end

go(demos)
for _,mode in ipairs({"demo","lang","kanten","loop","schmelze","schmiede","klimawechsel","sandsturm","material","live"}) do
    ui.select("mode",mode); assert(R.mode==mode)
end
C.command("material"); displayed("mode","material")
ui.select("seedRandom",true); assert(db.seedRandom)
C.command("seed 321"); displayed("seedRandom",false); assert(db.seed==321)
ui.select("mode","test")
assert(R.mode=="test" and R.manual.minute==1170 and R.manual.kind=="rain" and R.manual.level==2)
ui.select("testWeather","snow"); ui.select("testTime",390); ui.select("testLevel",3)
assert(R.manual.kind=="snow" and R.manual.minute==390 and R.manual.level==3)
C.command("test 19:37 regen leicht")
displayed("testTime",1177); displayed("testWeather","rain"); displayed("testLevel",1)
local custom=false
for _,choice in ipairs(setting("testTime").options()) do if choice.value==1177 then custom=true end end
assert(custom,"the time dropdown must represent the active custom minute")
ui.select("testWeather","clear"); displayed("testLevel",0)
assert(R.manual.kind=="clear" and R.manual.level==nil)
C.command("live"); displayed("mode","live")
assert(not setting("testLevel").enabled() and not setting("testTime").enabled() and not setting("testWeather").enabled())
print("Native Kontosteuerung, Rahmenmodule, Moduswahl und Einzeltest sind mit Slash-Befehlen synchron.")
