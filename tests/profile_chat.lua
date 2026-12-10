local C=dofile("tests/client.lua")
local A={}
for _,name in ipairs({"Live","Scene","Model","ProfileGeometry","ProfileBindings","ProfileClasses","ProfilePlayback","ProfileDriver"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end
local chatModule=loadfile("Skycoat/ProfileChat.lua")
if chatModule then chatModule("Skycoat",A) end
assert(A.weatherTargets.chat and A.weatherTargets.chat10,"the native windows must have prepared chat targets")

local contentReads,geometryReads=0,0
local function noContent()
    contentReads=contentReads+1
    error("accessed chat content or enumerated UI")
end
local function region(parent,kind)
    local r=C.native(parent,kind,0,0,1,1)
    local rect=r.GetRect
    function r:GetRect() geometryReads=geometryReads+1; return rect(self) end
    r.GetChildren,r.GetRegions,r.GetText,r.GetMessageInfo=noContent,noContent,noContent,noContent
    r.hooks={}
    function r:HookScript(event,fn)
        assert(not self.hooks[event],"duplicate "..event)
        self.hooks[event]=fn
    end
    function r:fire(event) if self.hooks[event] then self.hooks[event](self) end end
    function r:HasScript(event)
        return self.objectType~="Texture" and (event=="OnShow" or event=="OnHide" or event=="OnSizeChanged"
            or self.objectType=="EditBox" and (event=="OnEditFocusGained" or event=="OnEditFocusLost"))
    end
    function r:SetAlpha(a) self.alpha=a end
    return r
end
function hooksecurefunc(object,method,listener)
    local original=object[method]
    object[method]=function(...) original(...); listener(...) end
end
local function bounds(r,x,y,w,h) r.x,r.y,r.w,r.h=x+w/2,y+h/2,w,h end
GENERAL_CHAT_DOCK=region(UIParent,"Frame")
GeneralDockManager=GENERAL_CHAT_DOCK
GENERAL_CHAT_DOCK.overflowButton=region(GENERAL_CHAT_DOCK,"Button")
GENERAL_CHAT_DOCK.overflowButton.list=region(GENERAL_CHAT_DOCK.overflowButton,"Frame")
GENERAL_CHAT_DOCK.overflowButton.list.visible=false
function FCFDock_GetSelectedWindow(dock) return dock.selected end
local function fixture(id,docked)
    local name="ChatFrame"..id
    local f=region(UIParent,"ScrollingMessageFrame")
    f.GetID=function() return id end
    f.GetName=function() return name end
    if docked then f.isDocked,f.dock=1,GENERAL_CHAT_DOCK end
    _G[name]=f
    f.Background=region(f,"Texture")
    local topCorner,bottomCorner=region(f,"Texture"),region(f,"Texture")
    _G[name.."TopRightTexture"],_G[name.."BottomRightTexture"]=topCorner,bottomCorner
    f.Background.points={{"TOPLEFT",f,"TOPLEFT",-2,3},{"TOPRIGHT",f,"TOPRIGHT",15,3},
        {"BOTTOMLEFT",f,"BOTTOMLEFT",-2,-6},{"BOTTOMRIGHT",f,"BOTTOMRIGHT",15,-6}}
    topCorner.points={{"TOPRIGHT",f.Background,"TOPRIGHT",4,4}}
    bottomCorner.points={{"BOTTOMRIGHT",f.Background,"BOTTOMRIGHT",4,-4}}
    local rail=region(f,"Texture")
    rail.points={{"TOPRIGHT",topCorner,"BOTTOMRIGHT",0,0},{"BOTTOMRIGHT",bottomCorner,"TOPRIGHT",0,0}}
    for _,r in ipairs({f.Background,rail,topCorner,bottomCorner}) do
        function r:GetNumPoints() return #self.points end
        function r:GetPoint(i) return unpack(self.points[i]) end
    end
    _G[name.."Background"],_G[name.."RightTexture"]=f.Background,rail
    f.Background.path="Interface\\ChatFrame\\ChatFrameBackground"
    rail.path="Interface\\ChatFrame\\UI-ChatFrame-BorderLeft"
    topCorner.path="Interface\\ChatFrame\\UI-ChatFrame-BorderCorner"
    bottomCorner.path=topCorner.path
    function rail:GetTexCoord() return 1,0,1,1,0,0,0,1 end
    function rail:GetVertTile() return true end
    function rail:GetRotation() return 0 end
    function rail:GetNumMaskTextures() return 0 end
    for _,art in ipairs({rail,f.Background,topCorner,bottomCorner}) do
        function art:GetTextureFilePath() return self.path end
        function art:SetTexture(value) self.path=value end
        function art:GetVertexColor() return 1,1,1,self.vertexAlpha or 1 end
    end
    f.ResizeButton,f.ScrollBar,f.ScrollToBottomButton=region(f,"Button"),region(f,"EventFrame"),region(f,"Button")
    f.buttonFrame=region(f,"Frame")
    f.editBox=region(UIParent,"EditBox")
    f.editBox.chatFrame,f.editBox.visible=f,false
    function f.editBox:HasFocus() return self.focus or false end
    _G[name.."EditBox"]=f.editBox
    local tab=region(docked and GENERAL_CHAT_DOCK or UIParent,"Button")
    _G[name.."Tab"]=tab
    function f:layout(x,y,w,h)
        bounds(self,x,y,w,h)
        bounds(self.Background,x-2,y-6,w+17,h+9)
        bounds(rail,x+w+3,y-2,16,h+1)
        bounds(self.ScrollBar,x+w,y+26,8,h-26)
        bounds(self.ScrollToBottomButton,x+w-4,y+9,17,15)
        bounds(self.ResizeButton,x+w-1,y-6,16,16)
        bounds(self.buttonFrame,x-34,y,29,h)
        bounds(self.editBox,x-5,y-34,w+21,32)
        bounds(tab,x,y+h+3,75,32)
        if self.isDocked then bounds(GENERAL_CHAT_DOCK,x-2,y+h+3,w+17,30) end
    end
    function f:SetPoint(point,parent,relative,x,y)
        assert(point=="BOTTOMLEFT" and parent==UIParent and relative=="BOTTOMLEFT")
        self:layout(x,y,self.w,self.h)
    end
    function tab:SetPoint(point,parent,relative,x,y)
        assert(point=="BOTTOMLEFT" and parent==UIParent and relative=="BOTTOMLEFT")
        bounds(self,x,y,self.w,self.h)
    end
    f:layout(100,100,430,120)
    return f,rail
end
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
local readsBeforeMove=geometryReads
local oldRailX,oldRailY=rail10:GetCenter()
floating:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",620,210)
local movedX,movedY=rail10:GetCenter()
assert(movedX==oldRailX+20 and movedY==oldRailY+30 and not changed.chat10 and geometryReads==readsBeforeMove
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
local reads=geometryReads
for i=1,180 do A.profileRenderer:update({snow=.7},i/60,i/60,true) end
assert(geometryReads==reads and contentReads==0,"playback must never query chat geometry or private content")
assert(A.profileRenderer:visibleRegionCount()==1,"a visible registered layer plays on the stock border")
assert(A.profileRenderer:visibleRegionCount("chat")==0 and A.profileRenderer:visibleRegionCount("chat10")==1,
    "a per-target benchmark must count only the requested visible target")
print("Prepared chat windows follow native dock selection, resize and typing while preserving chat controls.")
