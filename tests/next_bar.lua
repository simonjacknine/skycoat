local C=dofile("tests/client.lua")
SkycoatDB={effectSetupComplete=true}
function IsAddOnLoaded(name) return name=="QuestTargets" end
local A=C.load()
assert(A.weatherTargets.nextbar,"Next! must bind the actual targeting bar")
local version="1.9.4"
C_AddOns={GetAddOnMetadata=function() return version end}
local deferred={}
C_Timer={After=function(delay,fn) assert(delay==0); deferred[#deferred+1]=fn end}
function hooksecurefunc(owner,key,fn)
    if type(owner)=="string" then fn,key,owner=key,owner,_G end
    local prev=assert(owner[key])
    owner[key]=function(...)
        local out={prev(...)}
        fn(...)
        return unpack(out)
    end
end
local notifications=0
local signal=A.weatherProfileChanged
function A.weatherProfileChanged(key,...)
    if key=="nextbar" then notifications=notifications+1 end
    return signal(key,...)
end
local checks=0
local function component(parent,kind,w,h)
    local r=C.native(parent,kind,600,300,w,h)
    r.strata=kind=="Button" and "MEDIUM" or "BACKGROUND"
    local rect=r.GetRect
    function r:GetRect() checks=checks+1; return rect(self) end
    function r:GetChildren() error("enumerated secure buttons") end
    function r:GetRegions() error("enumerated button contents") end
    function r:GetPoint() return unpack(self.point) end
    function r:GetNumPoints() return 1 end
    function r:SetPoint(...) self.point={...} end
    function r:SetAlpha(a) self.alpha=a end
    return r
end
local function coords(l,r,t,b,v)
    if v then return {l,b,r,b,l,t,r,t} end
    return {l,t,l,b,r,t,r,b}
end
local media="Interface\\AddOns\\QuestTargets\\Textures\\"
local function texture(parent,name,uv)
    local t=component(parent,"Texture",parent.w,parent.h)
    t.path,t.uv=media..name,uv
    function t:GetTextureFilePath() return self.path end
    function t:SetTexture(path) self.path=path end
    function t:GetTexCoord() return unpack(self.uv) end
    function t:GetNumMaskTextures() return 0 end
    function t:GetRotation() return 0 end
    function t:GetVertexOffset() return 0,0 end
    function t:GetVertexColor() return 1,1,1,self.paint or 1 end
    function t:SetVertexColor(_,_,_,a) self.paint=a end
    return t
end
local faceUV=coords(-.5/256,255.5/256,-6.5/256,249.5/256)
local buttons={}
for i,name in ipairs({"QuestTargetsMaster","QuestTargetsItemTree","QuestTargetsRareScannerMark","QuestTargetsMyTargets"}) do
    local b=component(UIParent,"Button",60,60)
    _G[name],buttons[i]=b,b
    b.normal,b.down=texture(b,"QuestCompassUp",faceUV),texture(b,"QuestCompassDown",faceUV)
    b.GetNormalTexture,b.GetPushedTexture=function(self) return self.normal end,function(self) return self.down end
end
local master=buttons[1]
master.point={"CENTER",UIParent,"CENTER",100,-200}
local plate=component(UIParent,"Frame",60,60)
plate.plate,plate.dividers={},{}
for i=1,3 do plate.plate[i]=texture(plate,"TargetBarPlate",{}) end
local function layout(members,d,gap,v,band,divider)
    for i,b in ipairs(buttons) do b.inBar,b.alpha=false,0 end
    local count=#members
    local span=(count-1)*(d+gap)
    local w,h=d+(v and 0 or span),d+(v and span or 0)
    local dx,dy=(v and 0 or span/2),(v and -span/2 or 0)
    master.w,master.h,master.barWidth,master.barHeight=d,d,w,h
    master.barOffsetX,master.barOffsetY=dx,dy
    local prev
    for i,index in ipairs(members) do
        local b=buttons[index]
        local along=(i-1)*(d+gap)
        b.w,b.h,b.x,b.y=d,d,600+(v and 0 or along),300-(v and along or 0)
        b.alpha=1
        if b~=master then
            b.inBar,b.barAnchor,b.barEdge,b.barGap=true,prev or master,prev and (v and "BOTTOM" or "RIGHT") or "CENTER",gap
            b.point={prev and (v and "TOP" or "LEFT") or "CENTER",b.barAnchor,b.barEdge,
                prev and not v and gap or 0,prev and v and -gap or 0}
        end
        for _,t in ipairs({b.normal,b.down}) do t.x,t.y,t.w,t.h=b.x,b.y,d,d end
        prev=b
    end
    master.barBorder=plate
    plate.barAnchor,plate.barOffsetX,plate.barOffsetY=buttons[members[1]],dx,dy
    plate.point={"CENTER",plate.barAnchor,"CENTER",dx,dy}
    plate.w,plate.h,plate.x,plate.y=w,h,600+dx,300+dy
    plate.plateBand,plate.plateSpan,plate.plateDiameter,plate.plateVertical=band,span,d,v
    plate.visible=band~=nil or divider~=nil
    plate.dividerCount,plate.dividerStyle=divider and count or 1,{texture=divider or "DividerWindrose"}
    plate.dividerSize,plate.dividerSpacing,plate.dividerVertical,plate.dividerPixel=d,gap,v,1
    for _,t in ipairs(plate.dividers) do t.visible=false end
    for i=1,plate.dividerCount-1 do
        local t=plate.dividers[i] or texture(plate,divider,{})
        local along=(i-.5)*(d+gap)-span/2
        t.visible,t.path=true,media..divider
        t.uv=coords(0,1,0,1,v)
        local thickness=divider=="DividerWindrose" and 9 or divider=="DividerBronzeChain" and 5 or 6
        t.w,t.h=v and d-8 or thickness,v and thickness or d-8
        t.x,t.y=plate.x+(v and 0 or along),plate.y-(v and along or 0)
        plate.dividers[i]=t
    end
    local cuts={0,.25,.75,1}
    for i,t in ipairs(plate.plate) do
        local length=i==2 and span or d/2
        local offset=(i-2)*(span/2+d/4)
        t.visible=band~=nil and length>0
        if band then t.uv=coords(cuts[i],cuts[i+1],band/4,(band+1)/4,v) end
        t.w,t.h=v and d or length,v and length or d
        t.x,t.y=plate.x+(v and 0 or offset),plate.y-(v and offset or 0)
        t.point={"CENTER",plate,"CENTER",t.x-plate.x,t.y-plate.y}
    end
end
local function expect(id,parent,w,h)
    local sample={width=w,height=h,layers={{class="snow",point="BOTTOM",relativePoint="BOTTOM",x=0,y=-2,
        width=2,height=2,phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"}}}}
    A.registerWeatherProfile("nextbar",id,sample)
    local host,anchor,profile,width,height,layout=A.resolveWeatherProfile("nextbar")
    assert(host==parent and anchor==parent and profile==sample and width==w and height==h and layout==id,id)
end
layout({1},60,10,false,nil)
master.barBorder=nil
expect("QuestTargets-Compass",master,60,60)
-- LayoutTargetButtons can first create barBorder while the master is already
-- visible. RenderMaster also rewrites its alpha on routine quest refreshes.
master:SetAlpha(1)
assert(#deferred==0,"unchanged visibility must not schedule an inspection")
local signalCount=notifications
CreateFrame("Frame",nil,UIParent)
master.barBorder=plate
assert(#deferred==1,"defer until the new anonymous plate has been assigned by Next")
deferred[1]()
deferred={}
assert(notifications==signalCount+1,"a first plate created without changing the existing master must signal")
layout({1,2,3,4},60,10,false,0,"DividerWindrose")
local horizontal="QuestTargets-Plate-H4-60x10-DividerWindrose"
for _,v in ipairs({"1.9.17","1.9.18","1.9.19"}) do
    version=v
    expect(horizontal,plate,270,60)
end
version="1.9.20"
assert(not A.resolveWeatherProfile("nextbar"),"an unverified release must leave the bar clear")
version="1.9.19"
CreateFrame("Frame",nil,UIParent)
assert(#deferred==0,"unrelated frames must not schedule plate discovery after Next creates its singleton")
local divider=plate.dividers[1]
signalCount=notifications
divider:SetVertexColor(1,1,1,0)
assert(notifications==signalCount+1,"hiding a painted divider must invalidate the current bar")
assert(not A.resolveWeatherProfile("nextbar"),"an invisible divider cannot carry the painted divider profile")
divider:SetVertexColor(1,1,1,1)
assert(notifications==signalCount+2,"restoring divider paint must wake the bar")
for _,size in ipairs({.65,1.3}) do
    UIParent.scale=size
    expect(horizontal,plate,270,60)
end
layout({2,3,4},40,12,true,1,"DividerBronzeChain")
expect("QuestTargets-Fill-V3-40x12-DividerBronzeChain",plate,40,144)
layout({1,4},18,0,true,2)
expect("QuestTargets-Rim-V2-18x0",plate,18,36)
layout({2},60,10,true,2)
expect("QuestTargets-Rim-V1",plate,60,60)
layout({2,4},60,10,true,nil,"TargetBarDivider")
expect("QuestTargets-Bare-V2-60x10-TargetBarDivider",buttons[2],60,60)
layout({2,3},60,10,false,nil)
expect("QuestTargets-Bare-H2-60x10",buttons[2],60,60)
local oldAlpha=plate.GetEffectiveAlpha
plate.GetEffectiveAlpha=function() return "restricted" end
plate.visible=true
assert(not A.resolveWeatherProfile("nextbar"),"an unreadable plate must not select bare compasses")
plate.GetEffectiveAlpha=oldAlpha
plate.visible=false
buttons[3].x=buttons[3].x+3
assert(not A.resolveWeatherProfile("nextbar"),"never treat separated compass buttons as a bar")
layout({1,2,3,4},60,10,false,0,"DividerWindrose")
plate.plate[3].uv[3]=0
assert(not A.resolveWeatherProfile("nextbar"),"reject wrong cap crop")
layout({1,2,3,4},60,10,false,0,"DividerWindrose")
plate.plate[3].x=plate.plate[3].x+5
assert(not A.resolveWeatherProfile("nextbar"),"reject moved plate cap")
layout({1,2,3,4},60,10,false,0,"DividerWindrose")
buttons[4].down.path=media.."Unknown"
assert(not A.resolveWeatherProfile("nextbar"),"pressed state must share the measured face")
buttons[4].down.path=media.."QuestCompassDown"
plate.dividers[1].path=media.."Unknown"
assert(not A.resolveWeatherProfile("nextbar"),"claim only the shown divider art")
plate.dividers[1].path=media.."DividerWindrose"
plate.dividers[1].w=40
assert(not A.resolveWeatherProfile("nextbar"),"oversized divider consumes the prepared gap")
plate.dividers[1].w=9
expect(horizontal,plate,270,60)
assert(A.profileRenderer:bind("nextbar",true))
local frame=C.frames[#C.frames]
assert(frame.parent==plate and frame.anchor==plate and frame.mouse==false and frame.wheel==false)
local state=A.newWeatherState(441)
local before=checks
for tick=1,150 do
    A.advanceWeather(state,720,"snow",2,1,.1,true,-10)
    A.profileRenderer:update(state,tick/10,tick/10,true,true)
end
assert(checks==before,"playback must never read bar geometry")
version="1.9.7-preview.20261212-153205-488Z"
C.loadAddon("Skycoat_Palettes")
for _,v in ipairs({true,false}) do
    for _,band in ipairs({0,false}) do
        layout({1,2,3},60,10,v,band or nil)
        local owner,anchor,wind,w,h,id=A.resolveWeatherProfile("nextbar")
        assert(owner==(band and plate or master) and owner==anchor)
        assert(w==(v and 60 or 200) and h==(v and 200 or 60) and id:find(v and "V3" or "H3"))
        local row=wind.layers[1]
        assert(row.class=="icewind" and row.loop.once and row.phases[1]:find(v and "NextV" or "NextH"))
        local classes={}
        for _,layer in ipairs(wind.layers) do
            classes[layer.class]=(classes[layer.class] or 0)+1
            if layer.class=="rainfilm" and (v or not band) then
                assert(layer.loop and #layer.phases==1,"a compass or vertical plate cannot hold standing water")
            end
            if not band and layer.class=="ice" then
                assert(layer.width<60 and layer.height<60,"frost spans an empty gap")
            end
        end
        assert(classes.icewind==1 and classes.snowdrift==1 and classes.ice and classes.icefringe and classes.snow and classes.snowfall and classes.rainfilm)
        assert(classes.rain and classes.storm and classes.runoff)
        if not band then
            assert(classes.rain==(v and 1 or 3) and classes.storm==classes.rain)
            assert(classes.runoff==4*classes.rain,"four independent outlets on each exposed compass")
            assert(classes.ice==3 and select(3,A.resolveWeatherProfile("nextbar"))==wind)
            assert(classes.icefringe==(v and 1 or 3) and classes.snow==(v and 1 or 3))
        end
    end
end
layout({1,2,3,4},60,10,false,0,"DividerWindrose")
local _,_,specific=A.resolveWeatherProfile("nextbar")
assert(specific.layers[1].class=="snow","the weather strip cannot replace a layout-specific palette")
print("Next! plate bands, real compass arrangements, dividers, input and geometry-free playback checked")
