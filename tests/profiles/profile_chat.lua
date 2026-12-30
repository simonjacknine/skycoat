local C=dofile("tests/client.lua")
local A={}
for _,name in ipairs({"Core/Constants","Core/Math","Climate/Daylight","Core/Live","Core/Model","Engine/ProfileGeometry","Engine/ProfileBindings","Profiles/Blizzard/ProfileClasses","Engine/ProfileTextures","Engine/ProfileMotion","Engine/ProfilePlayback","Engine/ProfileDriver"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end
local chatModule=loadfile("Skycoat/Profiles/Blizzard/ProfileChat.lua")
if chatModule then chatModule("Skycoat",A) end
assert(A.weatherTargets.chat and A.weatherTargets.chat10,"the native windows must have prepared chat targets")

local fixture,region,bounds,reads=dofile("tests/fixtures/chat_fixture.lua")(C)
local primary,rail1=fixture(1,true)
local combatLog,rail2=fixture(2,true)
local floating,rail10=fixture(10,false)
GENERAL_CHAT_DOCK.selected=primary
local docked,undocked="Blizzard-Chat-Docked","Blizzard-Chat-Undocked"
local function profile(x,y,width,height)
    return {width=16,height=121,layers={{class="snow",point="LEFT",relativePoint="LEFT",x=x,y=y,
        width=width,height=height,phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"}}}}
end
local painted=profile(9,0,4,36)
for _,key in ipairs({"chat","chat2","chat10"}) do
    A.registerWeatherProfile(key,docked,painted)
    A.registerWeatherProfile(key,undocked,painted)
end
local function bound(key,f,rail,layout,w,h)
    local parent,anchor,actual,width,height,id=A.resolveWeatherProfile(key)
    assert(parent==f and anchor==rail and actual==painted and width==w and height==h and id==layout,
        "expected "..key.." to resolve "..layout.." on its measured stock right border")
end
bound("chat",primary,rail1,docked,16,121)
bound("chat10",floating,rail10,undocked,16,121)
assert(not A.resolveWeatherProfile("chat2"),"an unselected tab must stay clear even during its visibility transition")
GENERAL_CHAT_DOCK.selected=combatLog
bound("chat2",combatLog,rail2,docked,16,121)
assert(not A.resolveWeatherProfile("chat"))
-- Blizzard_CombatLog positions quick filters above the message area. The
-- containing native background and its tiled border grow by exactly their height.
combatLog.CombatLogQuickButtonFrame=region(ChatFrame2Tab,"Frame")
bounds(combatLog.CombatLogQuickButtonFrame,100,223,438,24)
bounds(combatLog.Background,98,94,447,153)
bounds(rail2,533,98,16,145)
bound("chat2",combatLog,rail2,docked,16,145)
bounds(rail2,533,98,16,155)
bounds(combatLog.Background,98,94,447,163)
assert(not A.resolveWeatherProfile("chat2"),"ignore a stretched replacement border outside the native filter height")
bounds(rail2,533,98,16,145)
bounds(combatLog.Background,98,94,447,153)
bounds(combatLog.CombatLogQuickButtonFrame,542,155,78,24)
assert(not A.resolveWeatherProfile("chat2"),"protect combat log filter buttons moved against the rail")
bounds(combatLog.CombatLogQuickButtonFrame,100,223,438,24)
bounds(GENERAL_CHAT_DOCK.overflowButton.list,542,149,80,54)
GENERAL_CHAT_DOCK.overflowButton.list.visible=true
assert(not A.resolveWeatherProfile("chat2"),"protect the open list of chat tabs")
GENERAL_CHAT_DOCK.overflowButton.list.visible=false
bound("chat2",combatLog,rail2,docked,16,145)
floating:layout(600,180,550,240)
UIParent.scale=.75
bound("chat10",floating,rail10,undocked,16,241)

local changed={}
function A.weatherProfileChanged(key) changed[key]=(changed[key] or 0)+1 end
assert(A.profileRenderer:bind("chat10",true))
local readsBeforeMove=reads.geometry
local oldRailX,oldRailY=rail10:GetCenter()
floating:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",620,210)
local movedX,movedY=rail10:GetCenter()
assert(movedX==oldRailX+20 and movedY==oldRailY+30 and not changed.chat10 and reads.geometry==readsBeforeMove
    and A.profileRenderer:isBound("chat10"),"translating the whole window must carry the bound rail without waking it")
ChatFrame10Tab:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",620,454)
assert(changed.chat10==1,"independent tab placement must still invalidate its window")
A.profileRenderer:unbind("chat10")
local function fires(region,event)
    changed.chat10=0
    region:fire(event)
    assert(changed.chat10==1 and not changed.chat2,"chat geometry invalidates only its own window")
end
fires(floating,"OnSizeChanged")
floating.editBox.visible=true
floating.editBox.focus=true
fires(floating.editBox,"OnEditFocusGained")
assert(not A.resolveWeatherProfile("chat10"),"typing requires its own compatible prepared artwork")
A.registerWeatherProfile("chat10",undocked.."-Typing",painted)
bound("chat10",floating,rail10,undocked.."-Typing",16,241)
fires(floating.editBox,"OnEditFocusLost")
floating.editBox.focus=false
bound("chat10",floating,rail10,undocked,16,241)
local fx,fy,fw,fh=floating:GetRect()
local function obstruct(control)
    local x,y,w,h=control:GetRect()
    bounds(control,fx+fw+9,fy+80,16,100)
    assert(not A.resolveWeatherProfile("chat10"),"art overlaps "..control:GetObjectType())
    bounds(control,x,y,w,h)
    bound("chat10",floating,rail10,undocked,16,241)
end
for _,control in ipairs({floating.editBox,ChatFrame10Tab,floating.ScrollBar,
    floating.ScrollToBottomButton,floating.ResizeButton,floating.buttonFrame}) do obstruct(control) end

for _,unsafe in ipairs({profile(-20,0,40,28),profile(0,0,8,16),profile(10,-56,3,7)}) do
    A.registerWeatherProfile("chat10",undocked,unsafe)
    assert(not A.resolveWeatherProfile("chat10"),"unsafe artwork must not cross messages, scrollbar or grip")
end
A.registerWeatherProfile("chat10",undocked,painted)
-- Check a selected coordinated family and its entire native fall at bind
-- time. Detached pixels must stay off the chat text, scrollbar and grip.
local variants={width=16,height=121,variants={painted.layers}}
A.registerWeatherProfile("chat10",undocked,variants)
assert(select(3,A.resolveWeatherProfile("chat10"))==variants,"valid variant-only chat artwork must bind")
local crossing=profile(9,0,4,36)
crossing.layers[1].fall={x=-7,y=-1,seconds=1,fadeSeconds=.2}
A.registerWeatherProfile("chat10",undocked,crossing)
assert(not A.resolveWeatherProfile("chat10"),"a fall swept across the scrollbar")
local layer=crossing.layers[1]
local split=layer.fall
layer.fall=nil
split.intact,split.texture,split.rest=layer.phases[1],layer.phases[1],layer.phases[1]
split.after=layer.phases
layer.fracture=split
local _,_,safeProfile,_,_,_,_,blocked=A.resolveWeatherProfile("chat10")
assert(safeProfile==crossing and blocked[layer],"only the obstructed fracture should be skipped")
assert(A.profileRenderer:bind("chat10",true))
assert(not A.profileRenderer:bind("chat10",true),"unchanged guard must preserve the binding")
A.profileRenderer:update({snow=.7},1,1,true)
assert(A.profileRenderer:visibleRegionCount("chat10")==1,"ordinary material must remain visible")
A.profileRenderer:unbind("chat10")
A.registerWeatherProfile("chat10",undocked,painted)
local function rejected(object,field,value)
    local old=object[field]
    object[field]=value
    assert(not A.resolveWeatherProfile("chat10"),"unsupported chat "..field)
    object[field]=old
end
local secret={}
issecretvalue=function(value) return rawequal(value,secret) end
rejected(rail10,"path","Interface\\Custom\\Skin")
rejected(rail10,"forbidden",true)
rejected(rail10,"x",rail10.x-2)
rejected(rail10,"points",{{"CENTER",UIParent,"CENTER",0,0}})
rejected(ChatFrame10BottomRightTexture,"points",{{"BOTTOMRIGHT",floating,"BOTTOMRIGHT",0,0}})
rejected(floating.Background,"points",{{"CENTER",UIParent,"CENTER",0,0}})
rejected(rail10,"alpha",0)
rejected(rail10,"vertexAlpha",0)
rejected(rail10,"GetRotation",function() return .4 end)
rejected(rail10,"GetTexCoord",function() return 0,0,0,1,1,0,1,1 end)
rejected(floating,"isDocked",secret)
rejected(floating,"minimized",true)
rejected(floating,"visible",false)
rejected(floating.editBox,"HasFocus",function() return secret end)
floating:layout(600,180,550,240)
UIParent.scale=1.25
bound("chat10",floating,rail10,undocked,16,241)
changed.chat10=0
floating:SetAlpha(0)
assert(changed.chat10==1 and not A.resolveWeatherProfile("chat10"),"transparent native owner must release its slot")
floating:SetAlpha(.5)
assert(changed.chat10==2,"an initially transparent owner must be able to wake the binding")
bound("chat10",floating,rail10,undocked,16,241)
changed.chat10=0
rail10:SetAlpha(.7); rail10:SetAlpha(.5)
assert(changed.chat10==0,"native mouseover fades within the visible range must leave chat asleep")
rail10:SetAlpha(0)
assert(changed.chat10==1 and not A.resolveWeatherProfile("chat10"))
rail10:SetAlpha(.25)
assert(changed.chat10==2)
assert(A.profileRenderer:bind("chat10",true))
local before=reads.geometry
for i=1,180 do A.profileRenderer:update({snow=.7},i/60,i/60,true) end
assert(reads.geometry==before and reads.content==0,"playback must never query chat geometry or private content")
assert(A.profileRenderer:visibleRegionCount()==1,"a visible registered layer plays on the stock border")
assert(A.profileRenderer:visibleRegionCount("chat")==0 and A.profileRenderer:visibleRegionCount("chat10")==1,
    "a per-target count must include only the requested visible target")
print("Prepared chat windows follow native dock selection, resize and typing while preserving chat controls.")
