-- The shared action-bar preset must affect every native resolver and leave
-- the XP track, player face and independent per-surface switches alone.
local function prepare(C)
    SkycoatDB.effekt,SkycoatDB.player=3,true
    SkycoatDB.surfaceProfiles={actionbar=1}
    dofile("tests/fixtures/immersive_utility_fixture.lua")(C)
    dofile("tests/fixtures/unit_fixture.lua")(C)
    local atlas=C_Texture.GetAtlasInfo
    function C_Texture.GetAtlasInfo(name)
        if name:lower()=="ui-hud-unitframe-player-portraiton" then return {width=198,height=71} end
        return atlas(name)
    end
end
local C,A,_,fixture=dofile("tests/fixtures/action_winter_fixture.lua")(6257,true,false,prepare)
local driver=A.profileRenderer
C.verticalBars(true)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,20)
C.command("simulation 0")
local function settle() C.run(.7,30) end
local function panel(key,tier)
    local p=assert(driver:boundPlayback(key),key)
    assert(p.tier==tier and A.profileEffectTier(key)==tier,key.." tier "..p.tier)
    return p
end
local function visible(view,path)
    for _,texture in ipairs(view.frame.textures) do
        if texture.shown and texture.path:find(path,1,true) then return texture end
    end
end
local function hiddenButton()
    local main=panel("actionbar",3)
    local row=assert(visible(main,"Buttons/RowFull"))
    -- Sample button centres from the physical atlas mask after each rebind.
    local mask=assert(row.masks[1])
    assert(visible(main,"Buttons/RowS01").masks[1]==mask,"flakes must follow the frost mask")
    assert(mask.path=="ActionSlots")
    for i=1,12 do
        local x=6+(i-1)*47+22.5
        local column=math.floor((x-mask.x)/mask.w*256)
        local bits=math.floor((mask.y+28.5)/mask.h*256)*16+math.floor(column/16)
        local bit=column%16-2
        assert(math.floor(bits/2^bit)%2==(i==6 and 0 or 1),"button mask mismatch at "..i)
    end
    assert(not visible(main,"MainS02"),"covered bar painted the XP lip")
end

assert(A.actionBarProfile()==0 and A.surfaceProfile("actionbar")==1)
assert(not driver:isBound("actionbar") and visible(panel("actionbar2",3),"Buttons/RowFull"))
A.setSurfaceProfile("actionbar",0)
settle()
local player=panel("player",3)
local flakes=assert(visible(player,"Immersive/HUD/PlayerFlakes"))
local weather=A.runtime.sim
fixture.buttons[6].visible=false
C.event("ACTIONBAR_SLOT_CHANGED",6)
settle()
hiddenButton()
assert(visible(panel("actionmenu",3),"Buttons/MenuFull"))
assert(visible(panel("actionbar4",3),"Buttons/ColumnFull"))
A.setSurfaceEffectEnabled("actionbar2","snowfall",false)
A.setActionBarProfile(1)
settle()
assert(SkycoatDB.effekt==3 and A.runtime.sim==weather)
assert(panel("player",3)==player and flakes.shown and player.unitFace)
assert(visible(panel("xp",3),"VeilI03") and driver:boundLayout("xp")=="UI-HUD-ExperienceBar-Frame-Right")
assert(not driver:isBound("actionbar") and not driver:isBound("actionmenu") and not driver:isBound("actionbags"))
for _,key in ipairs({"actionbar2","actionbar4","actionbar5","actioncapleft","actioncapright"}) do
    assert(not visible(panel(key,1),"Immersive/"),key.." kept face artwork")
end
for _,key in ipairs(A.gamepadBarKeys) do assert(A.profileEffectTier(key)==1,key) end
assert(visible(panel("actionbar2",1),"GridS02Full"))

-- Individual choices can add detail to one horizontal bar, one vertical bar
-- and a single utility while the rest continue to follow the lighter preset.
A.setSurfaceProfile("actionbar",3)
assert(A.actionBarProfile()==1 and A.surfaceProfile("actionbar")==3)
A.setSurfaceProfile("actionbar2",3)
A.setSurfaceProfile("actionbar4",3)
A.setSurfaceProfile("actionmenu",3)
settle()
hiddenButton()
local bar=panel("actionbar2",3)
assert(visible(bar,"Buttons/RowFull"))
for _,row in ipairs(bar.classes.snowfall) do assert(not row.shown,"lost the local snowfall preference") end
assert(visible(panel("actionbar4",3),"Buttons/ColumnFull"))
assert(not visible(panel("actionbar5",1),"Buttons/ColumnFull"))
assert(visible(panel("actionmenu",3),"Buttons/MenuFull") and not driver:isBound("actionbags"))

A.setSurfaceProfile("actionbar",0)
settle()
assert(not driver:isBound("actionbar") and A.actionBarProfile()==1)

-- Preset requests during lockdown are saved but must not fit new geometry.
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local calls=C.observeProfiles(A)
A.setActionBarProfile(0)
A.setSurfaceProfile("actionbar4",2)
settle()
calls.stop()
assert(calls.resolutions==0 and A.actionBarProfile()==0 and A.surfaceProfile("actionbar4")==2)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
settle()
hiddenButton()
assert(not visible(panel("actionbar4",2),"Buttons/ColumnFull"))
assert(visible(panel("actionbar5",3),"Buttons/ColumnFull"))
assert(visible(panel("actionbags",3),"Buttons/BagsFull"))

-- A fixed group can also raise detail when the global preset is light.
C.command("effect subtle")
A.setActionBarProfile(3)
settle()
assert(not visible(panel("player",1),"Immersive/"))
hiddenButton()
panel("actionbar4",2)
C.command("module actionbar off")
settle()
assert(not driver:isBound("actionbar4") and driver:isBound("xp"))
C.command("module actionbar on")
settle()
panel("actionbar4",2)
hiddenButton()
A.resetSurfaceProfiles()
settle()
assert(A.actionBarProfile()==0 and A.surfaceProfile("actionbar4")==0)
assert(not driver:isBound("actionbar") and not driver:isBound("actionmenu"))
panel("actionbar4",1)
assert(not A.surfaceEffectEnabled("actionbar2","snowfall"))
-- Under XP a custom row has no outer flurry to hide a missing button
-- animation. Moving the only visible action must move its flakes too.
A.setSurfaceProfile("actionbar",3)
fixture.layout({count=11,padding=7,iconScale=1.5})
C.layout("UI_SCALE_CHANGED")
settle()
local main=panel("actionbar",3)
local frames,textures=#C.frames,#main.frame.textures
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
for _,i in ipairs({7,8,5,11,0}) do
    for j,b in ipairs(fixture.buttons) do b.visible=j==i end
    C.event("ACTIONBAR_SLOT_CHANGED",0)
    C.advance(1/60)
    local count=0
    for _,row in ipairs(main.classes.snowfall) do
        if row.shown then
            count=count+1
            local t=row.texture
            assert(t.x==(6+(i-1)*52)*1.5 and t.y==-9 and row.repeatGroup.playing,
                "button flakes missed the occupied slot")
        end
    end
    assert(count==(i==0 and 0 or 1),"wrong number of visible button flurries at slot "..i)
    assert(#C.frames==frames and #main.frame.textures==textures,"new regions in combat")
end
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
print("Action bar preset inheritance preserves player detail, hidden slots, XP ownership and effect choices.")
