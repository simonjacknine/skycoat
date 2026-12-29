-- Studio build 71427: the bar is 1192x17 even when the source atlas
-- reports 1020x13. Test the shipped banks through real settings callbacks.
local C,A,groups=dofile("tests/fixtures/action_winter_fixture.lua")(6257,false,true)
local driver=A.profileRenderer
local main=MainStatusTrackingBarContainer
local art=main.BarFrameTexture
local track=main:GetShownBar()
art.w,art.h=1192,17
C.layout("UI_SCALE_CHANGED")
C.command("test 19:30 snow heavy")
C.command("temperature cold")
C.run(110,30)
local base="UI-HUD-ExperienceBar-Frame"
local function expect(span)
    C.run(.3,60)
    local covered=span=="Covered"
    local full=span=="Full"
    local layout=base..(full and "" or "-"..span)
    local panels=C.actionPanels()
    for key,bar in pairs({actionbar2=MultiBarBottomLeft,actionbar3=MultiBarBottomRight}) do
        if bar:IsVisible() then
            assert(driver:isBound(key) and driver:visibleRegionCount(key)>0,key.." needs weather in "..span)
            local panel=assert(panels[key])
            local cover,fall=false,false
            for _,t in ipairs(panel.textures) do
                if t.shown and t.path:find("GridS02Full",1,true) then cover=true end
            end
            for _,g in ipairs(groups) do
                if g.texture.owner==panel and g.playing and g.texture.path:find("GridS01",1,true) then fall=true end
            end
            assert(cover and fall,key.." missing snow or moving flakes in "..span)
        else
            assert(not driver:isBound(key) and driver:visibleRegionCount(key)==0,key.." is hidden")
        end
    end
    assert(driver:isBound("actioncapleft") and driver:isBound("actioncapright"))
    if covered then
        assert(not driver:isBound("xp") and driver:visibleRegionCount("xp")==0)
    else
        assert(driver:boundLayout("xp")==layout,"no XP weather for "..span)
        local panel=assert(panels.xp)
        local prefix="ActionBar/XP"..(full and "" or span)
        assert(panel.anchor==art and panel.parent==UIParent and not panel.mouse)
        assert(panel.w==(full and 1192 or 596) and panel.h==17)
        if not full then assert(panel.point==span:upper()) end
        local snow,flakes,ice,fog,wind=false,false,false,false,false
        for _,t in ipairs(panel.textures) do
            if t.shown then
                assert(t.x==0 and t.w==panel.w,"XP weather must stop at the seam")
                if t.path=="Rain/XP"..(full and "" or span).."W01" then
                    assert(t.point=="TOPLEFT" and t.relative=="TOPLEFT" and t.y==30.5)
                    wind=true
                else
                    assert(t.point=="BOTTOMLEFT" and t.relative=="TOPLEFT" and t.y==-.75,
                        "the XP band should touch the rim and clear the fill by .25 units")
                end
                if t.path:find("S02",1,true) then assert(t.h>=12,"XP snow is still a hairline") end
                if t.path:find("S01",1,true) then assert(t.h>=26,"no falling room on XP") end
                snow=snow or t.path:find(prefix.."S02Full",1,true)
                ice=ice or t.path:find(prefix.."I01Full",1,true)
                fog=fog or t.path=="Fog/XPH02"
                flakes=flakes or t.path:find("XP"..(full and "" or span).."S01",1,true)
            end
        end
        assert(snow and ice and flakes and fog and wind,"incomplete XP palette "..span)
    end
    assert(MainActionBar:IsVisible() and not driver:isBound("actionbar") and driver:visibleRegionCount("actionbar")==0,
        "weather below the visible XP track in "..span)
    local panel=assert(panels.actionbar)
    for _,t in ipairs(panel.textures) do assert(not t.shown,"main strip still drawn in "..span) end
    for _,g in ipairs(groups) do assert(g.texture.owner~=panel or not g.playing,"main loop leaked in "..span) end
end
expect("Left")
-- Both frames can already report their visibility before the options proxy loads.
local getValue=Settings.GetValue
Settings.GetValue=function() return nil end
A.weatherProfileChanged("xp")
expect("Left")
Settings.GetValue=getValue
C.setActionBar(2,true)
expect("Covered")
-- Both bars reserve the rim, but the existence of XP still matters.
track.isExpBar=false
A.weatherProfileChanged("xp")
C.run(.3,60)
assert(driver:isBound("actionbar3") and driver:visibleRegionCount("actionbar3")>0)
assert(driver:visibleRegionCount("actionbar")>0,"reputation must release the main bar with both rows")
track.isExpBar=true
A.weatherProfileChanged("xp")
expect("Covered")
C.setActionBar(3,false)
expect("Right")
C.setActionBar(2,false)
expect("Full")
C.command("module xp off")
C.run(.3,60)
assert(not driver:isBound("xp") and not driver:isBound("actionbar"),"the native XP track is still visible")
main.visible=false
A.weatherProfileChanged("xp")
C.run(.3,60)
assert(driver:visibleRegionCount("actionbar")>0,"restore main even when the XP module is off")
main.visible=true
A.weatherProfileChanged("xp")
C.run(.3,60)
assert(not driver:isBound("actionbar"),"XP returned with the module off")
C.command("module xp on")
expect("Full")
track.isExpBar=false
A.weatherProfileChanged("xp")
C.run(.3,60)
assert(not driver:isBound("xp") and driver:isBound("actionbar"),"reputation must release the main bar")
C.command("status")
assert(table.concat(C.messages,"\n"):find("Experience Bar idle (no XP track)",1,true))
track.isExpBar=true
art.atlas=base.."-C60"
A.weatherProfileChanged("xp")
expect("Full")
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.event("UPDATE_BONUS_ACTIONBAR")
C.run(.3,60)
assert(driver:isBound("xp") and not driver:isBound("actionbar"))
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.setActionBar(3,true)
expect("Left")
main.visible=false
A.weatherProfileChanged("xp")
C.run(.3,60)
assert(driver:isBound("actionbar3") and driver:isBound("actionbar") and not driver:isBound("xp"))
main.visible=true
A.weatherProfileChanged("xp")
expect("Left")
print("XP winter follows all four 1192x17 layouts and releases the main bar when XP leaves.")
