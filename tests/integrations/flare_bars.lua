-- Independently movable FlareUI rows, default utilities and XP.
local spec=dofile("tests/contracts/Skycoat_FlareUI_fixture.lua")
local C,A=spec.open("early",{measureOnly=true,saved={tracker=false,effectSetupComplete=true,
    effekt=3,seed=6257,seedRandom=false,xp=true,actionbar=true}})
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
two.visible,three.visible=false,false
local ob={swapped=true,Holder=function(k) return holders[k] end,Cap=function() end,
    GridSize=function() return 562,45,12,2,12 end,FillCorner=function() return "BOTTOMLEFT" end,
    SlotOffset=function(_,i) return "BOTTOMLEFT",(i-1)*47,0 end,Buttons=function(k) return holders[k].buttons end,
    LayoutAll=function() end}
local xp=rect(UIParent,305,900,560,14)
xp.Left=rect(xp,305,900,560,14)
FlareUI_XPBar=xp
FlareUI={db={profile={actionbars={enabled=true}}},OwnBars=ob,DataBar={Place=function() end},XPBar={GetFrame=function() return xp end,Refresh=function() end}}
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
SlashCmdList.SKYCOATFLARE("start")
C.command("test night snow heavy")
C.command("temperature cold")
C.run(10,20)
assert(matrix.visible(A,"xp","icicle"),"no hanging ice on a floating XP bar")
-- A Data Bar refresh may be unrelated to the native menu and run in combat.
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
FlareUI.DataBar.Place()
settle()
for _,key in ipairs({"actionbar","actionbags","xp"}) do
    assert(matrix.visible(A,key,"snow"),key.." disabled by unrelated data update in combat")
end
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
settle()
local function ledge(key)
    assert(exposed(key),"missing exposed ledge "..key)
    for _,l in ipairs(view(key).profile.layers) do
        if l.snowCover then assert(l.height>=12,key.." squashed snow") end
    end
end
for _,k in ipairs({"actionbar","actionmenu","actionbags"}) do ledge(k) end
assert(view("actionmenu").detached and view("actionbags").detached,"stock utilities must stay passive")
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
assert(not view("xp").classes.icicle,"icicle hangs over lower buttons")
ledge("actionmenu")
ledge("actionbags")
moveXP(590,49)
ledge("actionbar")
clear("actionmenu")
clear("actionbags")
moveXP(305,900)
assert(view("xp").classes.icicle)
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
SlashCmdList.SKYCOATFLARE("stop")
settle()
for _,k in ipairs({"actionbar","actionbar2","actionmenu","actionbags","xp"}) do
    assert(not d:boundIntegration(k))
end
