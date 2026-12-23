local function has(panel,id)
    for _,t in ipairs(panel.textures) do
        if t.shown and t.path and t.path:find(id,1,true) then return t end
    end
end
local C,A,groups=dofile("tests/player_winter_fixture.lua")(6257,true,true)
local function book(texture)
    for _,g in ipairs(groups) do if g.texture==texture then return g end end
    error("missing native animation for "..texture.path)
end
local driver=A.profileRenderer
for _,key in ipairs({"player","target","minimap","minimapHeader"}) do
    assert(driver:isBound(key) or driver:bind(key,true))
    local _,_,profile=A.resolveWeatherProfile(key)
    local ledges,flows=0,0
    for _,row in ipairs(profile.layers) do
        if row.class=="rainfilm" then
            if row.loop then flows=flows+1 else ledges=ledges+1 end
        end
    end
    assert(flows==({player=11,target=11,minimap=14,minimapHeader=0})[key],key)
    assert(ledges==(key=="minimap" and 0 or 1),key)
end
local parent=A.resolveWeatherProfile("player")
local panel
for _,g in ipairs(groups) do
    if g.texture.owner.parent==parent then panel=g.texture.owner end
end
assert(panel)
local s=A.newWeatherState(6257)
local now=GetTime()+10
local function step(kind,level,seconds)
    for i=1,seconds*4 do
        now=now+.25
        A.advanceWeather(s,0,kind,level,1,.25,false,12)
        driver:update(s,now,now,true,1)
    end
end
step("rain",1,.25)
local rain=assert(has(panel,"Rain/PlayerR01"))
local showers=book(rain)
assert(rain.path=="Rain/PlayerR01Light" and showers.playing and not has(panel,"PlayerR04"))
step("rain",1,15)
local drop=assert(has(panel,"PlayerR04"))
assert(drop.alpha>0 and drop.alpha<.5 and has(panel,"Rain/PlayerR03").alpha==1)
assert(has(panel,"Rain/PlayerArcR03").alpha==math.ceil(s.wet*32)/32)
assert(not has(panel,"PlayerW02") and not has(panel,"PlayerR02"))
assert(not has(panel,"Rain/PlayerW01"))
step("rain",2,10)
local wind=assert(has(panel,"Rain/PlayerW01"))
assert(wind.sublevel==1 and book(wind).looping=="REPEAT")
assert(rain.path=="Rain/PlayerR01Medium")
step("rain",3,10)
assert(rain.path=="Rain/PlayerR01" and showers.plays==1,"density changes restarted the native rain clock")
step("storm",3,40)
assert(has(panel,"Rain/PlayerW02") and wind.shown and drop.alpha==1)
assert(rain.path=="Rain/PlayerR01Light" and rain.alpha<.25)
A.setProfileClassEnabled("storm",false)
step("storm",3,1)
assert(not has(panel,"PlayerW02") and rain.path=="Rain/PlayerR01" and drop.alpha==1)
A.setProfileClassEnabled("storm",true)
step("storm",3,1)
assert(has(panel,"PlayerW02") and rain.path=="Rain/PlayerR01Light")
assert(s.melt==0 and not has(panel,"Winter/R04"))
local counts={}
local updates=0
for _,g in ipairs(groups) do
    if g.texture.shown and g.texture.path:find("Rain/",1,true) then
        assert(g.playing and g.looping=="REPEAT" and not g.scripts.OnUpdate)
        counts[g]=g.plays
    end
end
assert(next(counts))
local prev=A.countBenchmark
A.countBenchmark=function(k,n)
    if k=="Profile texture assignments" or k=="Profile playback updates" then updates=updates+n end
end
for _,hz in ipairs({1,60}) do
    A.setProfileCadenceHz("fast",hz)
    step("storm",3,150)
end
A.countBenchmark=prev
assert(updates==0,updates)
for g,plays in pairs(counts) do assert(g.plays==plays) end
A.setProfileClassEnabled("runoff",false)
assert(not drop.shown and has(panel,"PlayerR01"))
A.setProfileClassEnabled("runoff",true)
step("storm",3,1)
assert(drop.shown)
step("clear",3,9)
assert(not has(panel,"PlayerR01") and not has(panel,"PlayerW02"))
assert(drop.shown and has(panel,"Rain/PlayerR03"))
step("clear",3,10)
local arc=assert(has(panel,"Rain/PlayerArcR03"))
assert(not drop.shown and has(panel,"Rain/PlayerR03") and arc.alpha>0 and arc.alpha<.2)
local ledge=has(panel,"Rain/PlayerR03")
assert(ledge.alpha>0 and ledge.alpha<.5,"the final wet film stayed opaque")
step("clear",3,90)
assert(not arc.shown and not has(panel,"Rain/") and not has(panel,"Surface/R03"))
-- Melt feeds the film and the existing thaw books only.
s.melt,s.thawFilm=1,.7
driver:update(s,now+1,now+1,true,1)
assert(has(panel,"Rain/PlayerR03") and has(panel,"Winter/R04") and not has(panel,"Rain/PlayerR01") and not drop.shown)

-- Clear-air gusts run beside heavy snowfall. D01 replaces them in sand.
s=A.newWeatherState(6257)
step("wind",3,10)
assert(wind.shown and book(wind).playing and not has(panel,"Rain/PlayerR") and not has(panel,"PlayerW02"))
step("snow",3,1)
assert(wind.shown and s.airWind>.62 and s.airWind<1)
step("snow",3,6)
assert(s.wind>0 and wind.shown and book(wind).playing and s.airWind==.62)
step("sand",3,.25)
assert(not wind.shown and not book(wind).playing and has(panel,"Sand/PlayerD01"))
step("sand",3,10)
assert(s.wind==.95 and s.airWind==0 and not wind.shown and has(panel,"Sand/PlayerD01"))
step("rain",2,.25)
assert(wind.shown and not has(panel,"Sand/PlayerD01"))

-- A strike is opt-in, seeded and independent of both rain intensity and
-- frame cadence. The client must never hold a bright cell while paused.
A.setProfileCadenceHz("flash",1)
s=A.newWeatherState(6257)
local strike=22.6-A.unit(s.seed,17)*13
local function flashAt(offset,sample,rate)
    driver:update(s,now+offset,strike+offset,sample,rate or 1)
    return has(panel,"Rain/PlayerL03")
end
s.kind,s.charge="storm",1
assert(not flashAt(.01,true))
SkycoatDB.blitz=true
s.kind="rain"
assert(not flashAt(.02,true))
s.kind="storm"
local flash=assert(flashAt(.03,true))
local bolt=book(flash)
assert(flash.sublevel==3 and bolt.playing and bolt.looping=="NONE")
assert(bolt.FlipBook.frames==8 and bolt.FlipBook.duration==.45 and not bolt.scripts.OnUpdate)
assert(not flashAt(.04,false,0) and not bolt.playing)
assert(flashAt(.05,false))
SkycoatDB.reduced=true
assert(not flashAt(.06,false) and not bolt.playing)
SkycoatDB.reduced=false
assert(not flashAt(11.25,true))
local plays=bolt.plays
assert(flashAt(11.31,false) and flashAt(11.72,true) and bolt.plays==plays+1)
assert(not flashAt(11.76,false) and not bolt.playing)
assert(flashAt(22.61,false))
bolt.playing=false
bolt.scripts.OnFinished()
assert(not flash.shown,"a late driver tick could expose the first cell again")
SkycoatDB.blitz=false

-- The shared row keeps its weather even when XP owns the ledge.
local fixture
C,A,groups,fixture=dofile("tests/action_winter_fixture.lua")(6257,false,false,
    dofile("tests/immersive_utility_fixture.lua"))
C.command("effect immersive")
C.command("test night storm heavy")
C.run(35,30)
for _,util in ipairs({{CharacterMicroButton,"Menu"},{KeyRingButton,"Bags"}}) do
    local strip
    for _,p in ipairs(C.frames) do
        if p.parent==UIParent and p.anchor==util[1] and #p.textures>0 then strip=p end
    end
    for _,id in ipairs({"R01","R03","R04","W02"}) do
        assert(has(strip,"Rain/"..util[2]..id))
    end
end
local function look(left,right,xp)
    C.setActionBar(2,left)
    C.setActionBar(3,right)
    C.run(.6,30)
    local p=C.actionPanels()
    for _,id in ipairs({"R03","R01","W02","R04"}) do
        assert(has(p.actionbar,"Rain/Row"..id) and not has(p.actionbar,"Rain/Main"))
        if left then assert(has(p.actionbar2,"Rain/Grid"..id)) end
        if right then assert(has(p.actionbar3,"Rain/GridB"..id)) end
        if xp then assert(has(p.xp,"Rain/"..xp..id))
        else assert(not A.profileRenderer:isBound("xp")) end
    end
end
look(false,false,"XP")
look(false,true,"XPLeft")
look(true,false,"XPRight")
look(true,true)
C.verticalBars(true)
C.run(.6,30)
for i=4,5 do
    local p=C.actionPanels()["actionbar"..i]
    assert(has(p,"Rain/ColumnR04") and has(p,"Rain/HeadR01") and has(p,"Rain/EastW02") and has(p,"Rain/WestR03"))
    assert(has(p,"Rain/HeadW01") and not has(p,"Rain/HeadL03"))
    for _,tex in ipairs(p.textures) do
        if tex.shown and tex.path:find("Rain/",1,true) then
            local moving=false
            for _,g in ipairs(groups) do
                if g.texture==tex then moving=g.playing and g.looping=="REPEAT" end
            end
            assert(moving,tex.path)
        end
    end
end
-- Custom grids use individual tiles. Rotating the same grid must remove
-- the little ledges on every face, including the incomplete final lane.
MainStatusTrackingBarContainer.visible=false
A.weatherProfileChanged("xp")
for _,horizontal in ipairs({true,false,true}) do
    fixture.layout({count=11,rows=3,padding=7,horizontal=horizontal,iconScale=1.5})
    C.layout("UI_SCALE_CHANGED")
    C.run(.6,30)
    local panel=C.actionPanels().actionbar
    assert(has(panel,"Rain/ButtonR04"))
    assert((has(panel,"Rain/ButtonR03")~=nil)==horizontal)
end
C.command("speed 0")
for _,g in ipairs(groups) do
    if g.texture.shown and g.texture.path:find("Rain/",1,true) then assert(not g.playing) end
end

C,A=dofile("tests/primary_chat_fixture.lua")(6257)
C.command("test night storm heavy")
C.run(24,30)
local chat=C.primaryPanel()
assert(not chat.mouse and not chat.wheel and chat:GetFrameLevel()==0 and chat:GetFrameStrata()=="LOW")
assert(has(chat,"SillR01") and has(chat,"SillW02") and has(chat,"SillR04"))
C.focus(ChatFrame1,true)
C.run(.6,30)
assert(has(chat,"Rain/LedgeR03"))
for _,tex in ipairs(chat.textures) do
    if tex.shown and tex.path:find("Rain/",1,true) then assert(tex.path:find("LedgeR03",1,true)) end
end
print("Rain, squalls, drying, dormant controls, XP, chat and 1200 stable samples verified.")
