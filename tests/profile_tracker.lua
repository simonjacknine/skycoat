local C = dofile("tests/client.lua")
local owner = ObjectiveTrackerFrame
local header, art = owner.Header, owner.Header.Background
local layout = "UI-QuestTracker-Primary-Objective-Header"
local metadata={width=300,height=40,file=8268356}
local getInfo=C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo=function(name)
    if name:lower()==layout:lower() then return metadata end
    return getInfo(name)
end
local minimize, label = header.MinimizeButton, header.Text
header.FilterButton=C.native(header,"Button",0,0,18,19)
local filter=header.FilterButton
filter.visible=false
minimize.x,minimize.y,minimize.w,minimize.h=header.x+120,header.y,18,19
filter.x,filter.y=minimize.x-20,minimize.y
label.x,label.y,label.w=header.x-19,header.y,208
local function anchors(region,...)
    region.point={...}
    function region:GetNumPoints() return 1 end
    function region:GetPoint() return unpack(self.point) end
    function region:SetPoint(...) self.point={...} end
end
anchors(label,"LEFT",header,"LEFT",7,0)
anchors(minimize,"RIGHT",header,"RIGHT",-1,0)
anchors(filter,"RIGHT",minimize,"LEFT",-2,0)
anchors(art,"CENTER",header,"CENTER",0,0)
function art:GetTextureFileID() return metadata.file end
function art:GetNumMaskTextures() return self.mask and 1 or 0 end
function art:GetTexCoord() return unpack(self.uv or {0,0,0,1,1,0,1,1}) end
function art:GetVertexOffset() return self.stretch or 0, 0 end
function art:GetRotation() return self.rotation or 0 end
function art:SetAtlas(value) self.atlas=value end
function art:SetAlpha(value) self.alpha=value end
function art:AddMaskTexture(value) self.mask=value end
function art:RemoveMaskTexture() self.mask=nil end
function header:SetShown(value) self.visible=value end
function owner:SetHeight(value) self.h=value end
function hooksecurefunc(object,method,listener)
    local original=object[method]
    object[method]=function(...) original(...); listener(...) end
end
local scans, reads=0,0
local rect=art.GetRect
function art:GetRect() reads=reads+1; return rect(self) end
for _, region in ipairs({owner,header,art}) do
    region.GetChildren=function() scans=scans+1; error("tracker child scan") end
    region.GetRegions=region.GetChildren
end
SkycoatDB={minimap=false,tracker=true,player=false,target=false,actionbar=false,xp=false,next=false,nextbar=false}
local A=C.load()
assert(A.weatherTargets.tracker,"the tracker still falls back to procedural edges")
C.command("test night snow heavy")
C.run(.3,60)
assert(not A.profileRenderer:isBound("tracker") and A.runtime.edges==nil and scans==0 and reads==0)
local profile={width=300,height=40,layers={{class="snow",point="TOP",relativePoint="TOP",x=-25,y=0,
    width=32,height=8,phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"}}}}
A.registerWeatherProfile("tracker",layout,profile)
assert(not A.resolveWeatherProfile("tracker"),"C60 cannot consume a retail header palette with the same atlas name and dimensions")
A.registerWeatherProfile("tracker",layout.."-C60",profile)
local function bound()
    local parent, anchor, p,w,h,id = A.resolveWeatherProfile("tracker")
    assert(parent==header and anchor==art and p==profile and w==300 and h==40 and id==layout.."-C60")
end
bound()
C.run(.3,60)
assert(A.profileRenderer:isBound("tracker"))
local before=reads
for i=1,20 do
    art:SetAlpha(.4+i/100)
    owner:SetHeight(220+i)
    C.event("QUEST_LOG_UPDATE")
    C.advance(.05)
end
assert(reads==before and scans==0)
art:AddMaskTexture(header)
C.run(.3,60)
assert(not A.profileRenderer:isBound("tracker"))
art:RemoveMaskTexture(header)
C.run(.3,60)
assert(A.profileRenderer:isBound("tracker"))
header:SetShown(false)
C.run(.3,60)
assert(not A.profileRenderer:isBound("tracker") and QuestObjectiveTracker.Header:IsVisible(),
    "a secondary quest section must never stand in for the primary header")
header:SetShown(true)
C.run(.3,60)
assert(A.profileRenderer:isBound("tracker"))
local secret={}
issecretvalue=function(v) return rawequal(v,secret) end
local function reject(object,key,value)
    local old=object[key]
    object[key]=value
    assert(not A.resolveWeatherProfile("tracker"),"invalid tracker accepted "..key)
    object[key]=old
    bound()
end
reject(header,"parent",UIParent)
reject(header,"w",262)
reject(art,"atlas","UI-QuestTracker-Secondary-Objective-Header")
reject(art,"point",{"CENTER",UIParent,"CENTER",0,0})
reject(art,"x",art.x+4)
reject(art,"uv",{1,0,1,1,0,0,0,1})
reject(art,"GetAtlas",function() return secret end)
reject(art,"GetRect",function() return secret,0,300,40 end)
reject(art,"IsAnchoringSecret",function() return true end)
reject(art,"GetTextureFileID",function() return secret end)
reject(metadata,"file",9999)
reject(label,"point",{"LEFT",header,"LEFT",7,10})
reject(minimize,"w",30)
filter:SetPoint("TOP",header,"TOP",0,0)
filter.visible=true
C.run(.3,60)
assert(not A.profileRenderer:isBound("tracker"),"a moved header control can occlude its weather")
filter:SetPoint("RIGHT",minimize,"LEFT",-2,0)
C.run(.3,60)
assert(A.profileRenderer:isBound("tracker"))
metadata.file=5320671
art:SetAtlas(layout)
C.run(.3,60)
assert(A.profileRenderer:boundLayout("tracker")==layout)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local beforeCombat=reads
art:SetAtlas("Unknown")
assert(not A.profileRenderer:isBound("tracker") and not A.resolveWeatherProfile("tracker") and reads==beforeCombat)
print("Prepared quest tracker binds the exact primary header sheet and keeps its controls clear.")
