local C = dofile("tests/client.lua")
local groups=dofile("tests/native_flight_fixture.lua")()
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
-- Exercise the shipped palettes, including a login with dry frost and no gust.
C.loadAddon("Skycoat_Palettes")
local driver=A.profileRenderer
local function painted(fragment)
    for _,panel in ipairs(C.frames) do
        if panel.parent==header and panel.anchor==art then
            assert(not panel.mouse and not panel.wheel)
            for _,t in ipairs(panel.textures) do
                if t.shown and t.path:find(fragment,1,true) then return t end
            end
        end
    end
end
for _,file in ipairs({8268353,5320671}) do
    metadata.file=file
    art:SetAtlas(layout)
    C.run(.3,60)
    assert(driver:boundLayout("tracker")==layout..(file==8268353 and "-C60" or ""))
    local s=A.newWeatherState(38)
    s.surfaceC,s.kind,s.frost=-12,"clear",1
    driver:update(s,200,200,true,1)
    assert(painted("I01Full") and painted("I03Full"),"missing dry frost or icicles on All Objectives")
    assert(not painted("S02") and not painted("IceWind"))
    s.kind,s.snow,s.fall,s.wind="snow",1,1,.6
    driver:update(s,201,201,true,1)
    assert(painted("S02Full") and painted("S01"),"missing tracker snow")
    local n,writes,was=reads,0,A.countBenchmark
    A.countBenchmark=function(name)
        if name=="Profile playback updates" or name=="Profile texture assignments" then writes=writes+1 end
    end
    for i=1,1200 do driver:update(s,201+i/60,201+i/60,true,1) end
    A.countBenchmark=was
    assert(reads==n and scans==0 and writes==0,"steady tracker weather performed work")
    s.kind,s.surfaceC,s.snow,s.fall,s.wind,s.melt="clear",12,.38,0,0,.7
    driver:update(s,222,222,true,1)
    assert(painted("R05Thaw") and painted("R04") and not painted("S01"))
    header:SetShown(false)
    C.run(.3,60)
    assert(not driver:isBound("tracker"))
    for _,g in ipairs(groups) do assert(g.texture.owner.parent~=header or not g.playing) end
    header:SetShown(true)
    C.run(.3,60)
    local wet=A.newWeatherState(38)
    wet.surfaceC,wet.kind,wet.wet,wet.rain=12,"rain",1,1
    driver:update(wet,223,223,true,1)
    assert(painted("R03") and painted("R01") and not painted("I03") and not painted("S02"),"tracker did not resume current weather")
    assert(painted("TrackerR04") and not painted("TrackerW02"))
    wet.kind,wet.charge="storm",1
    driver:update(wet,224,224,true,1)
    assert(painted("TrackerW02") and painted("TrackerR01"))
end
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local beforeCombat=reads
art:SetAtlas("Unknown")
assert(not A.profileRenderer:isBound("tracker") and not A.resolveWeatherProfile("tracker") and reads==beforeCombat)
print("Prepared quest tracker binds the exact primary header sheet and keeps its controls clear.")
