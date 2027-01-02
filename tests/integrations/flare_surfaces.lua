-- No upstream checkout required. Load all host families together without
-- a tracker API and check motion, visibility, invalidation and teardown.
local spec=dofile("tests/contracts/Skycoat_FlareUI_fixture.lua")
local C,A=spec.open("early",{measureOnly=true,saved={tracker=false,effectSetupComplete=true,
    effekt=3,seed=6257,seedRandom=false,player=true,target=true,minimap=true,xp=true,chat=true,actionbar=true}})
local driver=A.profileRenderer
local metadata=C_AddOns.GetAddOnMetadata
function C_AddOns.GetAddOnMetadata(id,key)
    if id=="FlareUI" and key=="Version" then return "7.4.12" end
    return metadata(id,key)
end
function GetBuildInfo() return "1.60.1","71346","",16001 end
function hooksecurefunc(obj,k,fn)
    local old=obj[k]
    obj[k]=function(...) old(...); fn(...) end
end
local function frame(parent,x,y,w,h)
    local f=C.native(parent,"Frame",x,y,w,h)
    function f:Hide() self.visible=false end
    function f:Show() self.visible=true end
    function f:SetAlpha(a) self.alpha=a end
    return f
end
local units={}
for i,key in ipairs({"player","target","focus"}) do
    local f=frame(UIParent,220,900-i*100,200,50)
    units[key]=f
    f.Overlay=frame(f,220,f.y,200,50)
    f.Cast=frame(f,220,f.y-34,200,14)
    f.Cast:Hide()
end
FlareUI_UnitFramesAPI={version=1,GetFrame=function(_,key) return units[key] end,GetPortrait=function() end}
MinimapCluster=frame(UIParent,1360,790,248,247)
MinimapCluster.DielFrame=frame(MinimapCluster,1460,708,42,42)
local map={Init=function(self) self.initialized=true end,IsSquare=function() return true end,
    Frame=frame(MinimapCluster,1360,790,248,247),
    SquareBorder=function() return {line=1.5,crop=2} end}
local holder=frame(UIParent,780,180,562,45)
holder.grid=frame(holder,780,180,562,45)
holder.grid.box=frame(holder.grid,780,180,562,45)
holder.layoutSettings={alwaysShow=false}
local slots={}
for i=1,12 do slots[i]=frame(holder.grid,521.5+47*(i-1),180,45,45) end
local ob={swapped=true,Holder=function(k) if k=="bar1" then return holder end end,Cap=function() end,
    GridSize=function() return 562,45,12,2,12 end,FillCorner=function() return "BOTTOMLEFT" end,
    SlotOffset=function(_,i) return "BOTTOMLEFT",(i-1)*47,0 end,Buttons=function() return slots end}
FlareUI_XPBar=frame(UIParent,780,850,560,14)
FlareUI_XPBar.Left=frame(FlareUI_XPBar,780,850,560,14)
ChatFrame3=frame(UIParent,230,240,400,160)
local skin=frame(ChatFrame3,230,240,400,160)
skin.Separator=frame(skin,230,292,380,2)
ChatFrame3.FlareUI_Skin=skin
local edit=frame(ChatFrame3,230,174,380,20)
ChatFrame3.editBox=edit
function edit:HasFocus() return self.focused end
local callbacks={}
EventRegistry={}
function EventRegistry:RegisterCallback(name,callback,owner)
    callbacks[name]=function(...) callback(owner,...) end
end
function EventRegistry:UnregisterCallback(name) callbacks[name]=nil end
local function focus(active)
    edit.focused=active
    local event="ChatFrame.OnEditBoxFocus"..(active and "Gained" or "Lost")
    if callbacks[event] then callbacks[event](edit) end
    C.run(.6,30)
    local name=active and "Blizzard-Chat-Undocked-Typing-FlareUI" or "Blizzard-Chat-Undocked-FlareUI"
    assert(driver:boundLayout("chat3")==name,"stale editor state after "..event)
end
FlareUI={db={profile={chat={enabled=true},minimap={enabled=true}}},Minimap=map,UnitFrames={},Chat={},
    MinimapBag={initialized=true,IsOn=function() return true end,Style=function() return "sundial" end},
    XPBar={GetFrame=function() return FlareUI_XPBar end},OwnBars=ob}
local command=SlashCmdList.SKYCOATFLARE
C.event("PLAYER_ENTERING_WORLD",false,false)
local function settle() C.run(.6,30) end
settle()
assert(not driver:boundIntegration("minimap"),"map claimed before FlareUI initialization")
map:Init()
settle()
local expected={player="full",target="full",focus="full",minimap="full",chat3="full",xp="full",actionbar="full"}
for key in pairs(expected) do assert(driver:boundIntegration(key)=="FlareUI",key) end
assert(not driver:isBound("minimapAddons"),"sundial drawer must stay clear")
-- An idle IM box stays visible and can receive focus from the client
-- without a Lua call to SetFocus or ClearFocus.
focus(true)
focus(false)
-- Air belongs to the ledge. Narrow sides keep contact weather, including
-- water draining from the ledge and powder released from its corners.
local air={snowfall=true,snowdrift=true,rain=true,storm=true,wind=true,lightning=true}
for key,count in pairs({minimap=2,chat3=1}) do
    local lanes={}
    for _,row in ipairs(driver:boundPlayback(key).profile.layers) do
        if row.width<=9 then
            local class=row.class
            assert(not air[class],key.." vertical "..class)
            lanes[class]=(lanes[class] or 0)+1
            if class=="snowslide" then
                assert(row.width>=5 and row.height<=53 and row.minEffect==2,key.." distorted slide")
                assert(row.motion.support=="snow" and row.loop.byAmount,key.." lost native slide timing")
            elseif class=="sandstorm" then
                assert(row.loop.support=="sand" and row.height<=50,key.." detached or stretched grains")
            end
        end
    end
    for _,class in ipairs({"snow","ice","rainfilm","runoff","snowslide","sandstorm"}) do
        assert((lanes[class] or 0)>=count,key.." missing side "..class)
    end
end
-- Compare the first tier for each native class. A representative
-- playback check alone would miss a layer accidentally gated to Immersive.
local function tiers(profile)
    local result={}
    local function add(rows,tier)
        for _,row in ipairs(rows or {}) do
            result[row.class]=math.min(result[row.class] or 4,tier or row.minEffect or 1)
        end
    end
    add(profile.layers)
    add(profile.immersive,3)
    for _,variant in ipairs(profile.variants or {}) do add(variant) end
    return result
end
local references={player="UI-HUD-UnitFrame-Player-PortraitOn",target="UI-HUD-UnitFrame-Target-PortraitOn-C60",
    minimap="UI-HUD-Minimap-Frame",xp="UI-HUD-ExperienceBar-Frame",actionbar="Blizzard-ActionBar-Horizontal"}
for key,layout in pairs(references) do
    local profile=driver:boundPlayback(key).profile
    for _,rows in ipairs({profile.layers,profile.immersive}) do
        for _,row in ipairs(rows) do assert(A.validWeatherLayer(row),key.." invalid "..row.class) end
    end
    local actual=tiers(profile)
    for name,tier in pairs(tiers(A.profileForLayout(key,layout))) do
        if key=="xp" and name=="icefringe" then assert(actual[name]==1,"free XP fringe")
        else assert(actual[name]==tier,key.." mismatched tier for "..name) end
    end
end
local weather=dofile("tests/helpers/weather_visibility.lua")
-- A visible upper rail alone used to pass the weather check while the
-- square map stayed bare. Inspect the playing textures over the terrain.
C.command("test night snow heavy")
C.command("temperature cold")
C.run(10,20)
local function glass(frost,flakes)
    settle()
    local v=driver:boundPlayback("minimap")
    local sides,fall=0,false
    for _,row in ipairs(v.classes.ice or {}) do
        local t=row.texture
        if row.shown and t.shown and t.alpha>0 and t.h==243 and t.x>0 and t.x+t.w<248 then
            sides=sides+1
        end
    end
    for _,row in ipairs(v.classes.snowfall or {}) do
        local t=row.texture
        if row.shown and t.shown and t.alpha>0 and t.h==243 and t.w==243 then
            assert(t.path=="Immersive/HUD/MinimapFlakes" and row.repeatGroup.playing,
                "missing native moving flakes with clear centre")
            fall=true
        end
    end
    assert(sides==(frost and 2 or 0) and fall==flakes,"wrong square map glass at tier "..v.tier)
end
for _,tier in ipairs({3,2,1,3}) do
    A.setSurfaceProfile("minimap",tier)
    glass(tier==3,tier==3)
end
A.setSurfaceEffectEnabled("minimap","snowfall",false)
glass(true,false)
A.setSurfaceEffectEnabled("minimap","snowfall",true)
A.setSurfaceEffectEnabled("minimap","ice",false)
glass(false,true)
A.setSurfaceEffectEnabled("minimap","ice",true)
A.setSurfaceProfile("minimap",0)
weather.check(C,A,expected)
local function segments(n)
    settle()
    local covers=driver:boundPlayback("actionbar").snowCovers
    assert(#covers==4)
    for _,cover in ipairs(covers) do
        local count=0
        for _,row in ipairs(cover.single) do if not row.slotHidden then count=count+1 end end
        assert(count==n,"stale empty slot")
    end
end
segments(1)
slots[5]:SetAlpha(0)
C.event("ACTIONBAR_SLOT_CHANGED",5)
segments(2)
slots[5]:SetAlpha(1)
C.event("ACTIONBAR_PAGE_CHANGED")
segments(1)
for _,host in ipairs({MinimapCluster,skin,holder}) do host:SetAlpha(0) end
settle()
for _,host in ipairs({MinimapCluster,skin,holder}) do host:SetAlpha(1) end
settle()
for key in pairs(expected) do assert(driver:boundIntegration(key)=="FlareUI",key.." failed to recover") end
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
units.target.Cast:Show()
settle()
assert(driver:visibleRegionCount("target")>0,"cast during combat hid the entire target")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
settle()
local _,mask=driver:boundPlayback("target")
assert(mask and mask.sand=="still" and mask.runoff=="hide","cast did not protect the lower rail")
C.command("test day sandstorm heavy")
C.run(10,20)
assert(weather.visible(A,"target","sandstorm"),"cast blocked airborne sand")
units.target.Cast:Hide()
settle()
assert(not select(2,driver:boundPlayback("target")),"stale cast mask")
command("stop")
settle()
assert(not callbacks["ChatFrame.OnEditBoxFocusGained"] and not callbacks["ChatFrame.OnEditBoxFocusLost"],
    "stopped chat retained focus callbacks")
for key in pairs(expected) do assert(not driver:boundIntegration(key),key.." escaped teardown") end
