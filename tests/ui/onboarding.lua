local function login(saved)
    SkycoatDB=saved
    local C=dofile("tests/client.lua")
    local A=C.load()
    assert(#C.settings.opened==0)
    return C,A,A.onboarding
end
local function click(button)
    assert(button:IsVisible() and button:GetObjectType()=="Button")
    button:GetScript("OnClick")(button,"LeftButton")
end
local function key(ui,name)
    assert(ui.frame:IsVisible())
    ui.frame:GetScript("OnKeyDown")(ui.frame,name)
end
local function hidden(C)
    assert(not SkycoatOnboarding:IsShown())
    for _,frame in ipairs(C.frames) do
        if frame.setup then
            for _,texture in ipairs(frame.textures) do
                assert(not texture.path,"hidden setup still references "..tostring(texture.path))
            end
        end
    end
    for _,group in ipairs(C.setupGroups) do
        assert(not group.playing and not group.texture.path,"hidden setup still holds a preview")
    end
end
local speeds={25,100,150}
local sequences={"Slow","Normal","Fast"}

-- Check the packaged panel and Eisgrat faces, including restored texture
-- coordinates after the window has been suspended or reopened.
local brand=assert(io.open("Skycoat/Media/Onboarding/Brand.tga","rb"))
local header=brand:read(18)
assert(header:byte(3)==2 and header:sub(13,18)==string.char(0,2,128,0,32,40))
assert(brand:seek("end")==18+512*128*4)
brand:close()
local base="Interface\\AddOns\\Skycoat\\Media\\Onboarding\\"
local function artwork(ui)
    assert(ui.brand.path==base.."Brand.tga")
    local uv=ui.brand.uv
    assert((uv[2]-uv[1])*512==ui.brand.w and (uv[4]-uv[3])*128==ui.brand.h)
    for _,skin in ipairs(ui.skins) do
        assert(skin.texture.path==base.."Art.blp")
        for _,coord in ipairs(skin.texture.uv) do assert(coord>=0 and coord<=1) end
    end
    assert(ui.next.icon.uv[1]==132/1024 and ui.back.icon.uv[1]==176/1024)
    assert(ui.next.textures[2].uv[3]==608/1024 and ui.back.textures[2].uv[3]==728/1024)
end
local function checkSheet(path,width,alphaDepth,codec)
    local file=assert(io.open(path:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
    local header=file:read(88)
    local size=file:seek("end")
    file:close()
    local function word(i)
        local a,b,c,d=header:byte(i,i+3)
        return a+b*256+c*65536+d*16777216
    end
    assert(header:sub(1,4)=="BLP2" and word(5)==1,path)
    assert(header:sub(9,12)==string.char(2,alphaDepth,codec,0),path)
    assert(word(13)==width and word(17)==1024 and word(21)==1172,path)
    assert(word(85)==width*1024/(codec==7 and 1 or 2) and size==word(21)+word(85),path)
end
checkSheet(base.."Art.blp",1024,8,7)
local function previews(C,ui,profile,paused)
    assert(ui.frame==SkycoatOnboarding and ui.frame:IsVisible() and #C.setupGroups==3)
    artwork(ui)
    for i,group in ipairs(C.setupGroups) do
        local sheet="Preview"..(profile or i)..(profile and sequences[i] or "Show")..".blp"
        assert(group.texture.path=="Interface\\AddOns\\Skycoat\\Media\\Onboarding\\"..sheet,sheet)
        checkSheet(group.texture.path,2048,0,0)
        local book=group.FlipBook
        assert(book.frames==54 and book.rows==8 and book.columns==8 and book.duration==7.2)
        assert(group.looping=="REPEAT" and not group.scripts.OnUpdate)
        if paused then
            assert(not group.playing)
            local cell=profile and 43 or 21
            local u,v=cell%8/8,math.floor(cell/8)/8
            local uv=group.texture.uv
            assert(uv[1]==u and uv[2]==u+.125 and uv[3]==v and uv[4]==v+.125)
        else
            assert(group.playing)
        end
    end
end

-- Each combination must work immediately. Changing the selection in place
-- leaves all three animation clocks alone, and Back retains both drafts.
for level=1,3 do
    for index,speed in ipairs(speeds) do
        local C,A,ui=login()
        local db,controls=SkycoatDB,C.settings.variables
        previews(C,ui)
        click(ui.cards[level])
        for _,group in ipairs(C.setupGroups) do assert(group.plays==1) end
        click(ui.next)
        previews(C,ui,level)
        click(ui.cards[index])
        for _,group in ipairs(C.setupGroups) do assert(group.plays==2) end
        click(ui.back); click(ui.next)
        assert(db.effekt==2 and db.simulationSpeed==100 and not db.effectSetupComplete)
        click(ui.next)
        assert(db.effekt==level and db.simulationSpeed==speed and db.effectSetupComplete)
        assert(controls.SKYCOAT_effekt.displayed==level and controls.SKYCOAT_simulationSpeed.displayed==speed)
        assert(A.runtime.simulationRate==speed/100 and A.runtime.effectRate==1)
        assert(not C.loadRequests.Skycoat_Preview and not A.preview,"setup must use its own built-in clips")
        hidden(C)
    end
end

-- Dismissing a draft is final for this session, including after another
-- loading screen. A fresh login retries the unfinished first run.
local C,A,ui=login()
click(ui.cards[1]); click(ui.next); click(ui.cards[3]); click(ui.close)
hidden(C)
assert(not SkycoatDB.effectSetupComplete and SkycoatDB.effekt==2 and SkycoatDB.simulationSpeed==100)
C.event("PLAYER_LEAVING_WORLD"); C.event("PLAYER_ENTERING_WORLD")
C.event("PLAYER_REGEN_ENABLED")
hidden(C)
C,A,ui=login(SkycoatDB)
click(ui.cards[3]); key(ui,"ESCAPE")
hidden(C)
assert(not SkycoatDB.effectSetupComplete)
C.command("setup")
previews(C,ui)
click(ui.next); click(ui.next)
assert(SkycoatDB.effectSetupComplete and SkycoatDB.effekt==2 and SkycoatDB.simulationSpeed==100)
C=login(SkycoatDB)
assert(not SkycoatOnboarding and #C.setupGroups==0)

C,A,ui=login()
click(ui.cards[3]); click(ui.next); click(ui.cards[1]); click(ui.back); click(ui.back)
hidden(C)
assert(SkycoatDB.effectSetupComplete and SkycoatDB.effekt==2 and SkycoatDB.simulationSpeed==100)
C=login(SkycoatDB)
assert(not SkycoatOnboarding)

-- A custom rate is kept by default and can be reselected after trying a
-- preset. Skipping a replay keeps the account values, even at 0%.
for _,speed in ipairs({0,75}) do
    C,A=login({effekt=3,simulationSpeed=speed,reduced=true})
    assert(not SkycoatOnboarding)
    C.command("options")
    local repeatSetup
    for row in pairs(C.settings.visible) do
        if row.button=="Repeat setup" then repeatSetup=row.onClick end
    end
    local close=SettingsPanel.Close
    SettingsPanel.Close=function() end -- Unsaved changes can keep native Settings open.
    repeatSetup()
    assert(not SkycoatOnboarding)
    SettingsPanel.Close=close
    repeatSetup()
    ui=A.onboarding
    assert(not SettingsPanel:IsShown())
    previews(C,ui,nil,true)
    click(ui.next)
    previews(C,ui,3,true)
    assert(ui.keep:IsVisible())
    click(ui.next)
    assert(SkycoatDB.simulationSpeed==speed)
    C.command("setup"); click(ui.cards[1]); click(ui.back)
    assert(SkycoatDB.effekt==3 and SkycoatDB.simulationSpeed==speed)
    C.command("setup"); click(ui.next); click(ui.cards[1]); click(ui.keep); click(ui.next)
    assert(SkycoatDB.simulationSpeed==speed)
    C.command("setup"); click(ui.next); click(ui.cards[2]); click(ui.next)
    assert(SkycoatDB.simulationSpeed==100 and SkycoatDB.reduced)
    hidden(C)
end

-- Keyboard focus stays visible and unrelated game keys pass through.
C,A,ui=login()
key(ui,"SPACE")
assert(ui.frame.propagate and not SkycoatDB.effectSetupComplete)
previews(C,ui)
key(ui,"TAB"); key(ui,"SPACE"); key(ui,"SPACE")
assert(ui.cards[3].mark.shown and not ui.frame.propagate and not SkycoatDB.effectSetupComplete)
previews(C,ui)
key(ui,"ENTER")
previews(C,ui,3)
key(ui,"SPACE")
assert(ui.frame.propagate and not SkycoatDB.effectSetupComplete)
key(ui,"ESCAPE")
hidden(C)

local locale=GetLocale
function GetLocale() return "deDE" end
C,A=login({simulationSpeed=75,effectSpeed=0})
C.command("setup")
ui=A.onboarding
previews(C,ui,nil,true)
UIParent.w,UIParent.h=800,450
C.event("DISPLAY_SIZE_CHANGED")
assert(ui.frame.scale*ui.frame.w<=UIParent.w and ui.frame.scale*ui.frame.h<=UIParent.h)
key(ui,"TAB"); assert(ui.cards[3].mark.shown and not ui.frame.propagate)
key(ui,"W"); assert(ui.frame.propagate)
key(ui,"SPACE"); key(ui,"ENTER")
assert(ui.keep.check.shown and ui.keep.label.text=="75 % beibehalten")
assert(ui.note.text=="Immersiv · Aufbau im Zeitraffer")
key(ui,"TAB"); key(ui,"TAB"); key(ui,"SPACE")
hidden(C)
assert(SkycoatDB.effekt==3 and SkycoatDB.simulationSpeed==75 and SkycoatDB.effectSpeed==0)
GetLocale=locale

-- Wait until every blocker has cleared. Interruptions suspend the draft
-- instead of following the ordinary Close/Escape path.
SkycoatDB=nil
local events={}
EventRegistry={RegisterCallback=function(_,name,listener) events[name]=listener end}
C=dofile("tests/client.lua")
A=C.loadAddon("Skycoat")
C.event("PLAYER_LOGIN"); C.event("ADDON_LOADED","Blizzard_Settings_Shared")
assert(not SkycoatOnboarding)
C.combat=true
C.event("LOADING_SCREEN_ENABLED"); C.event("PLAYER_ENTERING_WORLD"); C.event("LOADING_SCREEN_DISABLED")
assert(not SkycoatOnboarding)
C.combat=false; C.event("PLAYER_REGEN_ENABLED")
ui=A.onboarding
previews(C,ui)
for _,frame in ipairs(C.frames) do
    if frame.setup then assert(not frame:GetScript("OnUpdate")) end
end
key(ui,"LEFT"); key(ui,"ENTER"); key(ui,"DOWN")
previews(C,ui,1)
C.combat=true; C.event("PLAYER_REGEN_DISABLED")
hidden(C)
C.combat=false; C.event("PLAYER_REGEN_ENABLED")
previews(C,ui,1)
click(ui.motion); previews(C,ui,1,true)
C.event("LOADING_SCREEN_ENABLED"); hidden(C)
C.event("PLAYER_LEAVING_WORLD"); C.event("PLAYER_ENTERING_WORLD"); hidden(C)
C.event("LOADING_SCREEN_DISABLED"); previews(C,ui,1,true)
click(ui.motion); previews(C,ui,1)
events["EditMode.Enter"](); hidden(C)
events["EditMode.Exit"](); C.advance(0)
previews(C,ui,1)
key(ui,"ENTER"); hidden(C)
assert(SkycoatDB.effekt==1 and SkycoatDB.simulationSpeed==150 and not SkycoatDB.reduced)

-- Simulate an Apply between two driver ticks. Both old material clocks
-- must settle before the new rate takes effect, with just one repaint.
C,A=login({simulationSpeed=75,effectSpeed=200})
dofile("tests/fixtures/material_profile_fixture.lua")(A)
C.command("test night snow heavy")
local R=A.runtime
local real,sim=R.real,R.sim
C.command("setup")
ui=A.onboarding
click(ui.cards[3]); click(ui.next); click(ui.cards[3])
local updates,update=0,A.profileRenderer.update
function A.profileRenderer:update(...)
    updates=updates+1
    assert(SkycoatDB.effekt==3 and SkycoatDB.simulationSpeed==150)
    return update(self,...)
end
C.clock=C.clock+.4
click(ui.next)
assert(updates==1 and R.real==real and R.sim==sim and R.mode=="test" and R.manual.level==3)
assert(math.abs(real.age-.3)<1e-6 and math.abs(sim.age-.3)<1e-6)
C.advance(.2)
assert(math.abs(sim.age-.6)<1e-6 and math.abs(R.play-1.2)<1e-6 and SkycoatDB.effectSpeed==200)

-- A comparison only makes sense if all three books start on the same tick.
C,A,ui=login()
local timer,cold
C_Timer={After=function(seconds,callback)
    assert(not timer and seconds>0)
    timer=callback
end}
local function poll()
    local tick=assert(timer)
    timer=nil
    tick()
end
local function waiting()
    for _,g in ipairs(C.setupGroups) do
        assert(not g.playing and g.texture.alpha==0,"partially loaded comparison")
    end
end
for _,g in ipairs(C.setupGroups) do
    function g.texture:IsObjectLoaded() return self.path~=cold end
end
cold=base.."Preview2Normal.blp"
click(ui.next)
waiting()
poll()
waiting()
cold=nil
poll()
previews(C,ui,2)
for _,g in ipairs(C.setupGroups) do assert(g.plays==2 and g.texture.alpha==1) end
assert(not timer)

cold=base.."Preview3Show.blp"
click(ui.back)
waiting()
click(ui.next)
poll()
previews(C,ui,2)
for _,g in ipairs(C.setupGroups) do assert(g.plays==3) end
click(ui.back)
click(ui.motion)
waiting()
cold=nil
poll()
previews(C,ui,nil,true)
cold=base.."Preview2Slow.blp"
click(ui.next)
waiting()
for _=1,80 do poll() end
assert(not timer)
for _,g in ipairs(C.setupGroups) do assert(not g.playing and not g.texture.path) end
click(ui.motion)
waiting()
click(ui.close)
cold=nil
poll()
hidden(C)
assert(not timer)
print("Setup choices, custom rates, interruptions, native previews and material clocks verified.")
