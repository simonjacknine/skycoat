-- Forever splits the status container itself in half in gamepad UI.
-- Desktop row settings are retained while Blizzard switches interfaces.
local gamepad=false
InputUtil={IsGamepadUIEnabled=function() return gamepad end}
local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(6257,true,true)
local driver=A.profileRenderer
local main=MainStatusTrackingBarContainer
local art,track=main.BarFrameTexture,main:GetShownBar()
local base="UI-HUD-ExperienceBar-Frame"
local compact=base.."-Gamepad"
STATUS_BAR_CONTAINER_WIDTH_GAMEPAD=596

local function resize(w)
    main.w,track.w,art.w,art.h=w,w-3,w,17
end
local function switch(pad,w)
    gamepad=pad
    resize(w)
    C.event("INPUT_DEVICE_INTERFACE_TRANSITION")
    C.run(.6,30)
end
local function check()
    local parent,anchor,profile,w,h,id,side=A.resolveWeatherProfile("xp")
    assert(parent==track and anchor==art and id==compact,"596x17 gamepad XP rim not recognized")
    assert(A.xpWeatherSpan()=="FULL" and not side and not profile.xpSlots)
    assert(w==596 and h==17 and profile.width==510 and profile.height==17)
    assert(driver:boundLayout("xp")==compact and not driver:hasSlotXP())
    local panel=assert(C.actionPanels().xp)
    assert(panel.parent==UIParent and not panel.mouse and not panel.wheel)
    assert(panel.anchor==art and panel.w==w and panel.h==h)
    return panel
end
local function expect(...)
    local paths={}
    for _,t in ipairs(check().textures) do
        if t.shown then
            assert(t.x==0 and t.w==596,t.path.." split or overflowed the short rim")
            if t.path:find("XPS02",1,true) or t.path:find("XPLeftD02",1,true) then
                assert(t.point=="BOTTOMLEFT" and t.relative=="TOPLEFT" and t.y==-.75)
            end
            paths[#paths+1]=t.path
        end
    end
    local drawn=table.concat(paths," ")
    for i=1,select("#",...) do
        local token=select(i,...)
        assert(drawn:find(token,1,true),"absent "..token.." in "..drawn)
    end
end
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
assert(A.xpWeatherSpan()=="COVERED")
switch(true,596)
-- Desktop half profiles meet at a seam. The gamepad bar has two exposed
-- ends, so even a full deposit must taper on both sides.
local tga=dofile("tests/helpers/tga.lua")
local profile=select(3,A.resolveWeatherProfile("xp"))
for _,row in ipairs(profile.layers) do
    if row.class=="snow" or row.class=="ice" then
        tga(row.phases[#row.phases],function(x,_,alpha,width)
            assert(alpha<8 or x>0 and x<width-1,"hard XP edge at "..x.." in "..row.phases[1])
        end)
    end
end
expect("XPS02Full","XPLeftS01","XPI01")
for _,tier in ipairs({1,3,2}) do
    C.command("effect "..tier)
    C.run(.7,30)
    expect("XPS02Full","XPI01")
    local first=#C.messages+1
    C.command("status")
    assert(table.concat(C.messages,"\n",first):find("Experience Bar active ("..compact..")",1,true))
end
art.atlas=base.."-C60"
C.event("GAME_PAD_ACTIVE_CHANGED")
C.run(.5,30)
expect("XPS02Full")
C.command("test day rain heavy")
C.command("temperature hot")
C.run(25,30)
expect("XPLeftR01","XPLeftR03","XPLeftR04","XPLeftW01")
C.command("test day sandstorm heavy")
C.run(90,30)
expect("XPLeftD01","XPLeftD02")
dofile("tests/helpers/weather_visibility.lua").check(C,A,{xp="full"})

-- Retain the identity, visibility and geometry checks of the wide bar.
track.isExpBar=false
assert(not A.resolveWeatherProfile("xp"))
track.isExpBar=true
art.w=1192
assert(not A.resolveWeatherProfile("xp"))
art.w=596
track.w=594
assert(not A.resolveWeatherProfile("xp"))
track.w=593
main.Selection=C.native(main,"Frame",650,50,596,17)
assert(not A.resolveWeatherProfile("xp"))
main.Selection=nil
C.command("module xp off")
C.run(.4,30)
assert(not driver:isBound("xp"))
C.command("module xp on")
C.run(.4,30)
check()

-- A delayed resize must not leave the old interface's overlay active.
switch(false,596)
assert(not driver:isBound("xp"))
C.setActionBar(2,false)
switch(false,1192)
assert(driver:boundLayout("xp")==base.."-Left")
switch(true,1192)
assert(not driver:isBound("xp"))
switch(true,596)
check()
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
switch(false,1192)
assert(driver:visibleRegionCount("xp")==0,"old gamepad weather survived a locked mode change")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.6,30)
assert(driver:boundLayout("xp")==base.."-Left")
print("Gamepad XP uses its full 596-unit lip and restores desktop coverage after mode changes.")
