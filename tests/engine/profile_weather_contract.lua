-- Contract for docs/Skycoat-Wetterpaletten-Matrix.md. Check the final
-- registration per key AND layout, including optional and variant rows.
-- Signal coverage below is independent of geometry and client acceptance.
local C=dofile("tests/client.lua")
dofile("tests/fixtures/native_flight_fixture.lua")()
dofile("tests/fixtures/unit_fixture.lua")(C)
local atlas=C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo=function(name)
    if name:lower()=="ui-hud-unitframe-player-portraiton" then return {width=198,height=71} end
    return atlas(name)
end
local zone="Elwynn Forest"
function GetZoneText() return zone end
SkycoatDB={effekt=3,blitz=true,effectSetupComplete=true,seed=6257,seedRandom=false}
local A=C.load()
local api=SkycoatWeatherProfiles
local register,registerBar=A.registerWeatherProfile,api.RegisterActionBarPalette
local definitions,registered={},{}
local profiles={}
local function checkClasses(actual,expected,label)
    for name in expected:gmatch("%S+") do
        assert(actual[name],label.." missing "..name)
        actual[name]=nil
        registered[name]=true
    end
    assert(not next(actual),label.." unexpected "..tostring(next(actual)))
end
local function capture(key,id,p)
    register(key,id,p)
    profiles[key.."/"..id]=p
end
api.RegisterProfile,A.registerWeatherProfile=capture,capture
function api.RegisterActionBarPalette(id,strips,key,fit,buttons)
    -- The adapter adds button interiors after fitting an actual grid.
    assert(fit and buttons,id)
    for _,kind in ipairs({"horizontal","vertical","tiles"}) do
        local actual={}
        for _,row in ipairs(buttons[kind]) do actual[row.class]=true end
        for _,row in ipairs(buttons.water[kind]) do actual[row.class]=true end
        if kind=="tiles" then
            actual[buttons.flakes.class]=true
            actual[buttons.drops.class]=true
        end
        checkClasses(actual,"snow snowfall meltwater rain rainfilm runoff storm",id.."/"..kind)
    end
    assert(registerBar(id,strips,key,fit,buttons),id)
    return true
end
C.loadAddon("Skycoat_Palettes")

for _,def in ipairs(A.profileClasses) do definitions[def.id]=def end
local count=0
local function expect(key,id,expected)
    local label=key.."/"..id
    local p=assert(profiles[label],label)
    assert(A.hasWeatherProfile(key,id),label)
    profiles[label]=nil
    count=count+1
    local actual={}
    local function collect(row)
        if not row then return end
        local def=assert(definitions[row.class],label)
        actual[row.class]=true
        if row.class=="icicle" then assert(row.fracture,label) end
        if row.class=="sand" then assert(#row.phases==8 and #row.thaw==8,label) end
        if row.fracture then
            assert(A.profileFracture(row),label)
            if def.splitControl then actual[def.splitControl]=true end
        end
        collect(row.compact)
        for _,extra in pairs(row.byCover or {}) do collect(extra) end
    end
    local function rows(list)
        for _,row in ipairs(list or {}) do collect(row) end
    end
    rows(p.layers)
    rows(p.immersive)
    for _,variant in ipairs(p.variants or {}) do rows(variant) end
    checkClasses(actual,expected,label)
end

local cold="snow ice icefringe"
local wet=" rain rainfilm runoff storm"
local moving=cold..wet.." snowfall snowdrift"
local rim=moving.." icewind"
local lit=" fog lightning"
local sand=" sand sandstorm"
local header=rim..lit..sand.." meltwater"
local tracker=header.." wind"
local full=tracker.." glaze iceplate icicle snowslide snowlip"
expect("player","UI-HUD-UnitFrame-Player-PortraitOn",full.." icechips")
expect("target","UI-HUD-UnitFrame-Target-PortraitOn-C60",full.." icechips")
for _,suffix in ipairs({"-Boss-Gold","-Boss-Gold-Winged"}) do
    expect("target","UI-HUD-UnitFrame-Target-PortraitOn-C60"..suffix,
        tracker.." icicle icechips")
end
for _,suffix in ipairs({"-Boss-Rare-Silver-Winged","-Boss-Gold-Winged"}) do
    expect("target","UI-HUD-UnitFrame-Target-Rare-PortraitOn"..suffix,
        tracker.." icicle icechips")
end
expect("minimap","UI-HUD-Minimap-Frame",full)
expect("minimapHeader","ui-hud-minimap-header-button",header)
expect("minimapTracking","ui-hud-minimap-tracking-button",rim)
expect("minimapCalendar","ui-hud-minimap-calendar-button",rim)
expect("minimapAddons","ui-hud-minimap-addon-indicator",rim)
for _,suffix in ipairs({"","-C60"}) do expect("tracker","UI-QuestTracker-Primary-Objective-Header"..suffix,tracker) end
for _,suffix in ipairs({"","-Left","-Right","-Gamepad"}) do expect("xp","UI-HUD-ExperienceBar-Frame"..suffix,tracker) end

local bar="snow ice snowfall snowdrift icewind snowslide"..wet..lit..sand
for _,axis in ipairs({"Horizontal","Vertical"}) do
    expect("actionbar","UI-HUD-ActionBar-Frame-"..axis,bar.." wind")
    for n=1,8 do
        expect(n==1 and "actionbar" or "actionbar"..n,"Blizzard-ActionBar-"..axis,bar.." wind")
    end
end
for _,cap in ipairs({"Gryphon","Wyvern"}) do
    for _,side in ipairs({"Left","Right"}) do
        expect("actioncap"..side:lower(),"UI-HUD-ActionBar-"..cap.."-"..side.."-C60",bar)
    end
end
expect("actionmenu","Camelot-Menu","snow snowfall meltwater fog"..wet)
expect("actionbags","Camelot-Bags","snow snowfall meltwater fog"..wet)
for _,name in ipairs({"top","left","right","bottom","stance"}) do
    for _,size in ipairs({"32","40"}) do
        expect("gamepad"..name,"Blizzard-Gamepad-DPad-"..size,bar.." wind meltwater")
    end
end

local top=moving..lit..sand.." meltwater wind"
for n=1,10 do
    local key=n==1 and "chat" or "chat"..n
    for _,mode in ipairs({"Docked","Undocked"}) do
        local id="Blizzard-Chat-"..mode
        for _,edge in ipairs({"","-Exterior"}) do
            expect(key,id..edge,rim.." fog meltwater sandstorm snowslide")
            expect(key,id.."-Typing"..edge,cold)
        end
        expect(key,id.."-Top",top)
        expect(key,id.."-Typing-Top",cold.." rainfilm sand")
    end
end
assert(not next(profiles),tostring(next(profiles)))

-- Feed only native weather and location through the normal live driver.
-- Split controls share their parent sampler, so require actual releases too.
C.run(.5,20)
assert(A.profileRenderer:isBound("player"))
local state,seen=A.runtime.real,{}
local function live(where,id,power,seconds)
    zone=where
    C.weather={type=id,intensity=power}
    C.event("ZONE_CHANGED_NEW_AREA")
    C.run(seconds,20)
    for _,def in ipairs(A.profileClasses) do
        if def.sample(state)>0 then seen[def.id]=true end
    end
    assert(not seen.storm and not seen.lightning,where)
end
live("Elwynn Forest",4,1,5)
live("Elwynn Forest",99,1,5)
assert(not seen.rain and not seen.snowfall and not seen.sandstorm)
live("Duskwood",0,0,15)
assert(state.mist==.75 and state.wet==0)
live("Dun Morogh",2,.50,120)
assert(state.snowlipStage=="armed" and state.icicleBreaks>0 and state.iceWindSerial>0)
live("Dun Morogh",2,1,8)
assert(state.snowlipBreaks==1 and seen.snowdrift)
live("Ironforge",0,0,4)
assert(state.iceplateBreaks==1 and seen.meltwater)
live("Elwynn Forest",1,1,15)
assert(state.airWind==1 and seen.runoff)
live("Tanaris",3,1,20)
assert(state.airWind==0 and state.blow==1 and seen.sand)
for id in pairs(registered) do
    if id~="storm" and id~="lightning" then assert(seen[id],"unreached live class "..id) end
end
C.command("test night storm heavy")
C.run(3,20)
for _,id in ipairs({"storm","lightning"}) do assert(definitions[id].sample(A.runtime.sim)>0,id) end
SkycoatDB.blitz=false
assert(definitions.lightning.sample(A.runtime.sim)==0)
SkycoatDB.blitz,SkycoatDB.reduced=true,true
assert(definitions.lightning.sample(A.runtime.sim)==0)
print(count.." profile registrations and live vs preview weather classes passed.")
