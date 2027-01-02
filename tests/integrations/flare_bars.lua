-- Independently movable FlareUI rows, default utilities and XP.
local spec=dofile("tests/contracts/Skycoat_FlareUI_fixture.lua")
local C,A=spec.open("early",{measureOnly=true,saved={tracker=false,effectSetupComplete=true,
    effekt=3,seed=6257,seedRandom=false,xp=true,actionbar=true,surfaceProfiles={actionbar=1}}})
local tools
local remove=assert(SkycoatWeatherProfiles.RegisterIntegration("PresetCheck",{
    apiVersion=1,kind="hero",requiresPalettes=true,package="Skycoat_FlareUI",addon="FlareUI",
    resolveSurfaces=function(ctx)
        tools=ctx.tools
        return {{id="testbar",resolve=function() return false end}}
    end,
}))
assert(tools.unitPlate and tools.verticalStrips,"missing shared native contacts")
local left,right=tools.unitPlate(false),tools.unitPlate(true)
assert(left.class=="glaze" and right.class=="glaze" and left.fracture.texture~=right.fracture.texture)
assert(left.phases~=tools.unitPlate(false).phases and tools.verticalStrips()[1]~=tools.verticalStrips()[1])
remove()

function GetBuildInfo() return "1.60.1","71346","",16001 end
function C_AddOns.GetAddOnMetadata(id,key)
    if id=="FlareUI" and key=="Version" then return "7.4.12" end
end
function hooksecurefunc(obj,key,fn)
    local old=obj[key]
    obj[key]=function(...) old(...); fn(...) end
end
local function rect(parent,x,y,w,h,kind)
    local f=C.native(parent,kind or "Frame",x+w/2,y+h/2,w,h)
    function f:SetPoint(left,bottom) self.x,self.y=left+w/2,bottom+h/2 end
    function f:Hide() self.visible=false end
    function f:Show() self.visible=true end
    return f
end
UIParent.w,UIParent.x=1500,750
local function utility(x,w,h,fw,lw)
    local host=rect(UIParent,x,0,w,h)
    host.BorderArt=rect(host,x-6,-5,w+10,h+11,"Texture")
    host.BorderArt.atlas,host.isHorizontal="UI-HUD-ActionBar-Frame",true
    return host,rect(host,x,0,fw,h,"Button"),rect(host,x+w-lw,0,lw,h,"Button")
end
MicroMenu,CharacterMicroButton,MainMenuMicroButton=utility(562,302,40,32,32)
BagsBar,KeyRingButton,MainMenuBarBackpackButton=utility(867,315,45,33,45)
local holders={}
local function bar(i,x,y)
    local h=rect(UIParent,x,y,562,45)
    h.grid=rect(h,x,y,562,45)
    h.grid.box=rect(h.grid,x,y,562,45)
    h.layoutSettings={alwaysShow=true}
    h.buttons={}
    for j=1,12 do h.buttons[j]=rect(h.grid,x+(j-1)*47,y,45,45,"CheckButton") end
    holders["bar"..i]=h
    return h
end
local one,two,three=bar(1,0,0),bar(2,0,49),bar(3,576,49)
one.borderArt=rect(one,-6,-5,572,56,"Texture")
for i,b in ipairs(one.buttons) do b.alpha=(i==5 or i==7) and 1 or 0 end
two.visible,three.visible=false,false
local ob={swapped=true,Holder=function(k) return holders[k] end,Cap=function() end,
    GridSize=function() return 562,45,12,2,12 end,FillCorner=function() return "BOTTOMLEFT" end,
    SlotOffset=function(_,i) return "BOTTOMLEFT",(i-1)*47,0 end,Buttons=function(k) return holders[k].buttons end,
    LayoutAll=function() end,MainArt=function(h,s)
        if s.hideArt then h.borderArt:Hide() else h.borderArt:Show() end
    end}
local xp=rect(UIParent,305,900,560,14)
xp.Left=rect(xp,305,900,560,14)
FlareUI_XPBar=xp
FlareUI={db={profile={actionbars={enabled=true}}},OwnBars=ob,DataBar={Place=function() end},XPBar={GetFrame=function() return xp end,Refresh=function() end}}
FlareUI.ActionBars={ApplyMenuBags=function() end}
local xpChecks=0
function FlareUI.XPBar:ShouldLoad()
    if C.combat then xpChecks=xpChecks+1 end
    return not self.disabled
end
local d=A.profileRenderer
local matrix=dofile("tests/helpers/weather_visibility.lua")
local function settle() C.run(.6,30) end
local function view(key) return assert(d:boundPlayback(key),key.." missing") end
local function exposed(key)
    local v=d:boundPlayback(key)
    return v and v.snowCovers and #v.snowCovers>0 or false
end
local function clear(key)
    assert(not exposed(key),"buried top "..key)
    local v=d:boundPlayback(key)
    if v then
        assert(#v.profile.layers==0,"residual air or spill on "..key)
        for _,layer in ipairs(v.profile.immersive) do assert(layer.minEffect==3) end
    end
end
C.event("PLAYER_ENTERING_WORLD",false,false)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(10,20)
assert(matrix.visible(A,"xp","icicle"),"no hanging ice on a floating XP bar")
-- An incompatible XP module must not break shadow calculations on the bars.
local getXP=FlareUI.XPBar.GetFrame
FlareUI.XPBar.GetFrame=true
ob:LayoutAll()
settle()
assert(exposed("actionbar"),"incompatible XP API disabled working action bars")
FlareUI.XPBar.GetFrame=getXP
ob:LayoutAll()
settle()
-- A saved main-bar override can leave just the rim on an Immersive HUD.
-- Restoring inheritance brings back frost and flakes across the framed row.
local function mainFaces(expected)
    local v=view("actionbar")
    local faces,flakes=0,0
    for _,id in ipairs({"snow","snowfall"}) do
        for _,row in ipairs(v.classes[id] or {}) do
            local t=row.texture
            if row.shown and t.path:find("Immersive/Buttons/",1,true) then
                if expected==12 then
                    assert(t.w==562 and t.x==0,"missing full-row effect on visible buttons")
                else
                    assert(t.w==45 and t.x==282,"weather over a hidden button")
                end
                if id=="snow" then faces=faces+(t.w==562 and 12 or 1)
                else
                    assert(row.repeatGroup.playing and t.alpha>0,"inactive button flakes")
                    flakes=flakes+1
                end
            end
        end
    end
    assert(faces==expected and flakes==(expected>0 and 1 or 0),"missing main-bar frost or flakes")
end
assert(matrix.visible(A,"actionbar","snow") and matrix.visible(A,"actionbar","snowfall"))
mainFaces(0)
A.setSurfaceProfile("actionbar",0)
settle()
mainFaces(12)
for _,b in ipairs(one.buttons) do b.alpha=1 end
C.event("ACTIONBAR_SLOT_CHANGED",0)
settle()
-- A Data Bar refresh may be unrelated to the native menu and run in combat.
C.combat=true
-- Lockdown can begin just before the combat notification. Restore a
-- hidden endpoint in the same frame and reuse its prepared strip.
MainMenuMicroButton:Hide()
FlareUI.ActionBars.ApplyMenuBags()
assert(not d:isBound("actionmenu"),"missed the initial lockdown notification")
MainMenuMicroButton:Show()
FlareUI.ActionBars.ApplyMenuBags()
C.advance(1/60)
assert(d:isBound("actionmenu"),"same-frame restore lost the menu")
C.event("PLAYER_REGEN_DISABLED")
FlareUI.DataBar.Place()
settle()
for _,key in ipairs({"actionbar","actionbags","xp"}) do
    assert(matrix.visible(A,key,"snow"),key.." disabled by unrelated data update in combat")
end
-- A detached panel follows its first button. Losing the other end or
-- returning ownership must suppress the stale panel even in lockdown.
local calls=C.observeProfiles(A)
MainMenuMicroButton:Hide()
FlareUI.ActionBars.ApplyMenuBags()
settle()
assert(not d:isBound("actionmenu"),"missing menu bookend left a floating strip in combat")
MainMenuMicroButton:Show()
FlareUI.ActionBars.ApplyMenuBags()
settle()
assert(d:isBound("actionmenu"),"restored menu did not reuse prepared weather")
-- LayoutAll checks the whole HUD before XP changes later in the same
-- frame. Even a sleeping driver must see the final state exactly once.
local timers,sleeping=C_Timer
C_Timer={NewTimer=function()
    sleeping=true
    return {Cancel=function() sleeping=false end}
end}
C.command("simulation 0")
C.command("speed 0")
settle()
local before=xpChecks
ob.LayoutAll()
assert(sleeping,"a single unchanged check woke the driver")
FlareUI.XPBar.disabled=true
for i=1,30 do FlareUI.XPBar:Refresh() end
assert(xpChecks==before+1,"duplicate callbacks repeated synchronous checks")
assert(not sleeping,"the driver slept through the final change")
settle()
assert(not d:isBound("xp"),"same-frame XP change left the old panel active")
assert(xpChecks==before+2,"duplicate callbacks need one final visibility check")
assert(sleeping,"visibility checks kept the driver awake")
ob.swapped=false
ob.LayoutAll()
settle()
for _,key in ipairs({"actionbar","actionmenu","actionbags","xp"}) do
    assert(not d:isBound(key),key.." retained obsolete ownership in combat")
end
calls.stop()
assert(calls.resolutions==0,"combat visibility requested a new layout")
ob.swapped,FlareUI.XPBar.disabled=true,false
C_Timer=timers
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.command("speed 100")
C.command("simulation 100")
settle()
assert(matrix.visible(A,"xp","snow"),"XP was not reacquired after combat")
local function ledge(key)
    assert(exposed(key),"missing exposed ledge "..key)
    for _,l in ipairs(view(key).profile.layers) do
        if l.snowCover then assert(l.height>=12,key.." squashed snow") end
    end
end
for _,k in ipairs({"actionbar","actionmenu","actionbags"}) do ledge(k) end
assert(view("actionmenu").detached and view("actionbags").detached,"stock utilities must stay passive")
-- FlareUI's borderless menu and collapsible bags hide their metal with
-- alpha alone. Folding the strip actually hides the buttons.
local config=FlareUI.db.profile.actionbars
config.borderlessMenu,config.collapsibleBags=true,true
MicroMenu.BorderArt.alpha,BagsBar.BorderArt.alpha=0,0
FlareUI.ActionBars.ApplyMenuBags()
settle()
ledge("actionmenu")
ledge("actionbags")
CharacterMicroButton:Hide()
KeyRingButton:Hide()
FlareUI.ActionBars.ApplyMenuBags()
settle()
assert(not d:isBound("actionmenu") and not d:isBound("actionbags"),"folded strips kept weather")
CharacterMicroButton:Show()
KeyRingButton:Show()
config.borderlessMenu,config.collapsibleBags=false,false
MicroMenu.BorderArt.alpha,BagsBar.BorderArt.alpha=1,1
FlareUI.ActionBars.ApplyMenuBags()
settle()
ledge("actionmenu")
ledge("actionbags")
matrix.check(C,A,{actionbar="full",actionmenu="full",actionbags="full",xp="full"})
two:Show()
three:Show()
ob.LayoutAll()
settle()
for _,k in ipairs({"actionbar","actionmenu","actionbags"}) do clear(k) end
matrix.check(C,A,{actionbar2="full",actionbar3="full",actionbar="snow rain",actionmenu="utility",actionbags="utility"})
C.command("effect balanced")
settle()
for _,k in ipairs({"actionbar","actionmenu","actionbags"}) do assert(d:visibleRegionCount(k)==0) end
C.command("effect immersive")
two:Hide()
three:Hide()
ob.LayoutAll()
settle()
local function moveXP(x,y)
    xp.Left:SetPoint(x,y)
    xp:SetPoint(x,y)
    settle()
end
moveXP(0,68)
clear("actionbar")
for i,b in ipairs(one.buttons) do b.alpha=i==7 and 1 or 0 end
C.event("ACTIONBAR_SLOT_CHANGED",0)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(10,20)
clear("actionbar")
mainFaces(12)
-- XP shelters the top in both modes. Changing only the two look
-- settings must still rebuild the interior without changing exposure.
one.layoutSettings.hideArt,one.layoutSettings.alwaysShow=true,false
ob.MainArt(one,one.layoutSettings)
settle()
mainFaces(1)
one.layoutSettings.alwaysShow=true
ob.MainArt(one,one.layoutSettings)
settle()
mainFaces(12)
one.layoutSettings.hideArt,one.layoutSettings.alwaysShow=false,true
ob.MainArt(one,one.layoutSettings)
settle()
mainFaces(12)
assert(not view("xp").classes.icicle,"icicle hangs over lower buttons")
ledge("actionmenu")
ledge("actionbags")
moveXP(590,49)
ledge("actionbar")
clear("actionmenu")
clear("actionbags")
moveXP(305,900)
assert(view("xp").classes.icicle)
-- One icon on bar 3 above the menu and bags. The frame remains a
-- continuous surface even when FlareUI hides unassigned buttons.
three.borderArt=rect(three.grid,570,44,572,56,"Texture")
three:Show()
for i,b in ipairs(three.buttons) do b.alpha=i==3 and 1 or 0 end
local function look(art,always)
    local settings=three.layoutSettings
    settings.hideArt,settings.alwaysShow=not art,always
    ob.MainArt(three,settings)
    settle()
    local v=view("actionbar3")
    local span=art or always
    local snow,flakes,wet=false,false,false
    for _,row in ipairs(v.profile.immersive) do
        if span then
            assert(row.x==0 and row.width==562,"visible empty buttons lost interior "..row.class)
        else
            assert(row.x==94 and row.width==45,"hidden button acquired "..row.class)
        end
        if row.class=="snow" then snow=true end
        if row.class=="snowfall" then flakes=true end
        if row.class=="rainfilm" then wet=true end
    end
    assert(snow and flakes and wet,"missing interior weather")
    if not art and not always then
        assert(v.slotLayout and v.slotLayout.bits==4,"bare bar lost its single button")
        ledge("actionmenu")
        ledge("actionbags")
        return
    end
    assert(#v.snowCovers>0,"visible frame or button grid missing weather")
    for _,cover in ipairs(v.snowCovers) do
        assert(#cover.single==1 and cover.single[1].texture.w==(art and 572 or 562),
            "frame or visible grid split at empty buttons")
    end
    clear("actionmenu")
    clear("actionbags")
end
look(false,false)
look(true,false)
-- The checkbox stays on while the artwork is temporarily unreadable.
-- Fall back to the full button grid until the metal bounds return.
three.borderArt.alpha=0
ob.LayoutAll()
settle()
assert(view("actionbar3").profile.immersive[1].width==562,"lost the frame art setting")
three.borderArt.alpha=1
ob.LayoutAll()
settle()
matrix.check(C,A,{actionbar3="full"})
look(true,true)
look(false,true)
look(false,false)
three.buttons[3].alpha=0
C.event("ACTIONBAR_SLOT_CHANGED",3)
settle()
assert(not d:isBound("actionbar3"),"empty hidden bar still playing")
look(false,true)
look(true,false)
look(true,true)
three:Hide()
-- Never shrink a 12-button sheet onto each isolated icon. Sample native
-- crown windows, use the narrow storm head, and leave the holes open.
two:Show()
two.layoutSettings.alwaysShow=false
for i,b in ipairs(two.buttons) do b.alpha=i%4==0 and 1 or 0 end
ob.LayoutAll()
settle()
local function sockets()
    local v=view("actionbar2")
    assert(v.slotLayout and v.slotLayout.bits==2184,"missing native occupancy mask")
    for _,cover in ipairs(v.snowCovers) do
        local n=0
        for _,row in ipairs(cover.single) do
            if not row.slotHidden then
                n=n+1
                assert(row.cropped and row.texture.w==45 and row.texture.x==(4*n-1)*47,"squeezed crown")
            end
        end
        assert(n==3,"wrong number of sparse caps")
    end
    for _,class in ipairs({"rain","storm"}) do
        local n=0
        for _,row in ipairs(v.classes[class]) do
            if not row.slotHidden and row.slotLayer.band then
                assert(row.slotLayer.band.surface=="head" and row.texture.w==51,"compressed wide rain")
                n=n+1
            end
        end
        assert(n==3)
    end
end
sockets()
matrix.check(C,A,{actionbar2="full"})
sockets()
assert(exposed("actionbar"),"sparse row hid the entire main bar")
two.buttons[4].alpha=0
C.event("ACTIONBAR_SLOT_CHANGED",4)
settle()
assert(view("actionbar2").slotLayout.bits==2176)
-- Separate horizontal projections in the same HUD. A remote bar shelters nothing.
two.grid.y=480
two.layoutSettings.alwaysShow=true
two.grid.scale=.75
ob.LayoutAll()
settle()
ledge("actionbar")
-- A 20-unit screen gap gives 40 local units on a half-scale row.
-- The clearance required by the icicles uses XP units.
one:Hide()
two.grid.scale=.5
two.grid.y=22.5
two.grid.x=281
moveXP(0,42.5)
assert(not view("xp").classes.icicle,"scaled row hit an XP icicle")
clear("actionbar2")
two.layoutSettings.alwaysShow=false
for _,b in ipairs(two.buttons) do b.alpha=0 end
C.event("ACTIONBAR_SLOT_CHANGED",0)
settle()
assert(view("xp").classes.icicle,"empty row blocked XP")
assert(not d:isBound("actionbar2"),"empty sparse row catches weather")
-- Only the left half of this half-scale grid is under XP. An icon at
-- the far right must not hide the tips above the empty left-hand slots.
two.buttons[12].alpha=1
moveXP(-420,42.5)
assert(view("xp").classes.icicle,"a distant button blocked XP ice")
two.buttons[1].alpha=1
C.event("ACTIONBAR_SLOT_CHANGED",1)
settle()
assert(not view("xp").classes.icicle,"XP ice overlaps a visible button")
two.buttons[1].alpha,two.buttons[12].alpha=0,0
moveXP(0,42.5)
two.borderArt=rect(two.grid,275,-5,572,56,"Texture")
two.layoutSettings.hideArt=false
ob.MainArt(two,two.layoutSettings)
settle()
assert(not view("xp").classes.icicle,"XP ice overlaps an empty metal frame")
two.layoutSettings.hideArt=true
ob.MainArt(two,two.layoutSettings)
settle()
assert(view("xp").classes.icicle,"XP ice did not return after hiding the frame")
-- XP can also sit under a bar. Preserve the exposed half of the rim.
two.grid.y=140.5
two.layoutSettings.alwaysShow=true
moveXP(0,30)
local half=view("xp")
assert(half.slotLayout and half.slotLayout.halves[1].hidden and not half.slotLayout.halves[2].hidden,
    "sheltered half of XP not masked")
two.grid.scale=1
two.grid.y=70
ob.LayoutAll()
settle()
assert(not d:isBound("xp"),"XP completely under a bar still collects weather")
-- One occupied slot should shade just its projection, including after a
-- fully sheltered XP bar has been released and needs a fresh binding.
two.layoutSettings.alwaysShow=false
two.buttons[4].alpha=1
C.event("ACTIONBAR_SLOT_CHANGED",4)
settle()
local partial=view("xp").slotLayout.halves
assert(partial[1].bits>0 and partial[1].bits<4095 and not partial[2].hidden,"XP gaps did not reopen")
matrix.check(C,A,{xp="full",actionbar2="full"})
two.buttons[4].alpha=0
two.borderArt:SetPoint(275,42.5)
two.layoutSettings.hideArt=false
ob.MainArt(two,two.layoutSettings)
settle()
ledge("actionbar2")
assert(not d:isBound("xp"),"XP visible through an empty frame")
matrix.check(C,A,{actionbar2="full"})
SlashCmdList.SKYCOATFLARE("stop")
settle()
for _,k in ipairs({"actionbar","actionbar2","actionmenu","actionbags","xp"}) do
    assert(not d:boundIntegration(k))
end
