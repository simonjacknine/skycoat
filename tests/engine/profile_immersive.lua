local seed=6257
local C,A,groups,fixture=dofile("tests/fixtures/action_winter_fixture.lua")(seed,false,false,
    dofile("tests/fixtures/immersive_utility_fixture.lua"))
local driver=A.profileRenderer
local function panelFor(anchor)
    for _,p in ipairs(C.frames) do
        if p.anchor==anchor and p.parent==UIParent and #p.textures>0 then
            assert(not p.mouse and not p.wheel)
            return p
        end
    end
    error("missing detached overlay")
end
local function count(panel,pattern)
    local n=0
    for _,t in ipairs(panel.textures) do
        if t.shown and t.path:find(pattern,1,true) then n=n+1 end
    end
    return n
end
local function tier(id)
    local world=A.runtime.sim
    C.command("effect "..id)
    C.run(.6,60)
    assert(A.runtime.sim==world and SkycoatDB.effekt==id)
end
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
local xp=MainStatusTrackingBarContainer
local main=panelFor(MainActionBar.BorderArt)
assert(not driver:isBound("actionbar") and not driver:isBound("actionmenu") and not driver:isBound("actionbags"))
tier(3)
local menu,bags=panelFor(CharacterMicroButton),panelFor(KeyRingButton)
assert(count(menu,"MenuFull")==1 and count(bags,"BagsFull")==1)
assert(count(menu,"MenuS01")==1 and count(bags,"BagsS01")==1)
assert(main:GetFrameLevel()>MainActionBar:GetFrameLevel()+2)
local function layout(left,right)
    C.setActionBar(2,left)
    C.setActionBar(3,right)
    C.run(.4,60)
    local panels=C.actionPanels()
    assert(driver:isBound("actionbar") and count(main,"RowFull")==1 and count(main,"RowS01")==1)
    assert(count(main,"ActionBar/Main")==0 and count(main,"Harmony/Main")==0,"main lip competes with XP")
    assert(count(panels.actioncapleft,"Buttons/LeftFull")==1 and count(panels.actioncapright,"Buttons/RightFull")==1)
    if left and right then assert(not driver:isBound("xp"))
    else
        local suffix=left and "-Right" or right and "-Left" or ""
        assert(driver:boundLayout("xp")=="UI-HUD-ExperienceBar-Frame"..suffix)
        assert(count(panels.xp,"VeilI03")==1)
    end
    for i,shown in ipairs({left,right}) do
        local key="actionbar"..(i+1)
        if shown then
            assert(count(panels[key],"RowFull")==1 and count(panels[key],"GridS02Full")==1)
        else assert(not driver:isBound(key)) end
    end
end
layout(false,false)
layout(false,true)
layout(true,true)
layout(true,false)
C.verticalBars(true)
C.run(.6,60)
for i=4,5 do assert(count(C.actionPanels()["actionbar"..i],"ColumnFull")==1) end
C.command("speed 0")
assert(count(main,"RowFull")==1)
for _,g in ipairs(groups) do if g.texture.owner==main then assert(not g.playing) end end
C.command("speed 100")
C.run(.4,30)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
assert(driver:isBound("actionbar") and count(main,"RowFull")==1)
xp.visible=false
A.weatherProfileChanged("xp")
assert(not driver:isBound("actionbar"),"never reposition a stale panel during combat")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.7,60)
assert(count(main,"RowFull")==1 and count(main,"MainS02Full")==1)
-- A short row or column never paints the empty cell. Exercise nonstandard
-- padding and scales independently from the default shared strip.
for _,horizontal in ipairs({true,false}) do
    fixture.layout({count=11,rows=3,padding=7,horizontal=horizontal,iconScale=1.5})
    C.layout("UI_SCALE_CHANGED")
    C.run(.6,60)
    local found=0
    for _,t in ipairs(main.textures) do
        if t.shown and t.path:match("/Button[ABC]Full$") then
            found=found+1
            local x,y=t.x/1.5,-t.y/1.5
            assert(t.w==67.5 and t.h==67.5 and (x-6)%52==0 and (y-6)%52==0)
            assert(not (horizontal and y==6 and x==162 or not horizontal and x==110 and y==162))
        end
    end
    assert(found==11,found)
end
MainMenuMicroButton.x=MainMenuMicroButton.x-27
A.weatherProfileChanged("actionmenu")
C.run(.3,30)
assert(not driver:isBound("actionmenu") and driver:isBound("actionbags"))
fixture.layout({count=12,rows=1,padding=2,horizontal=true,iconScale=1})
xp.visible=true
C.layout("UI_SCALE_CHANGED")
C.run(.6,60)
tier(2)
assert(not driver:isBound("actionbar") and not driver:isBound("actionbags"))
assert(count(main,"Immersive/")==0 and main:GetFrameLevel()==MainActionBar:GetFrameLevel())
tier(1)
assert(not driver:isBound("actionbar"))
tier(3)
assert(count(main,"RowFull")==1)
C.command("module actionbar off")
C.run(.5,30)
assert(not driver:isBound("actionbar") and not driver:isBound("actionbags"))
print("Immersive native bars, independent tray anchors, XP ownership, combat, scale and short rows verified.")
