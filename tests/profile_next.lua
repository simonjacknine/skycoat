local C=dofile("tests/client.lua")
SkycoatDB={effectSetupComplete=true}
function IsAddOnLoaded(name) return name=="QuestTargets" end
local A=C.load()
assert(A.weatherTargets.next,"Next! must supply a prepared quest window target")
local reads=0
local function component(parent,kind,x,y,w,h,atlas)
    local obj=C.native(parent,kind,x,y,w,h,atlas)
    local rect=obj.GetRect
    function obj:GetRect() reads=reads+1; return rect(self) end
    function obj:SetAlpha(a) self.alpha=a end
    function obj:SetAtlas(a) self.atlas=a end
    function obj:GetNumMaskTextures() return 0 end
    function obj:GetRotation() return 0 end
    function obj:GetVertexOffset() return 0,0 end
    function obj:GetVertexColor() return 1,1,1,1 end
    function obj:GetChildren() error("enumerated protected controls") end
    function obj:GetRegions() error("enumerated protected controls") end
    return obj
end
function hooksecurefunc(owner,key,fn)
    if type(owner)=="string" then fn,key,owner=key,owner,_G end
    local prev=assert(owner[key])
    owner[key]=function(...)
        local out={prev(...)}
        fn(...)
        return unpack(out)
    end
end
local cues={}
function A.weatherProfileChanged(key) cues[key]=(cues[key] or 0)+1 end
local function add(key,id,w,h)
    local profile={width=w,height=h,layers={{class="snow",point="BOTTOM",relativePoint="BOTTOM",x=0,y=-2,
        width=2,height=2,phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"}}}}
    A.registerWeatherProfile(key,id,profile)
end
local function bound(key,id,parent,anchor,w,h)
    local p,a,_,width,height,layout=A.resolveWeatherProfile(key)
    assert(p==parent and a==anchor and width==w and height==h and layout==id,"expected "..id)
end
local ver="1.9.4"
C_AddOns={GetAddOnMetadata=function(addon,key) assert(addon=="QuestTargets" and key=="Version"); return ver end}
local window,slice=dofile("tests/next_window_fixture.lua")(component)
window.strata="MEDIUM"
local full="QuestTargets-Window-Metal-282x354"
local strip="QuestTargets-Window-Metal-Bottom"
add("next",full,282,354)
add("next",strip,102,100)
bound("next",full,slice,slice,282,354)
window.scale=.72
bound("next",full,slice,slice,282,354)
slice.TopLeftCorner.file=2406979
assert(not A.resolveWeatherProfile("next"),"a retail corner sheet reuses the C60 atlas name")
slice.TopLeftCorner.file=8069116
local originalCrop=slice.TopEdge.GetTexCoord
slice.TopEdge.GetTexCoord=function() return .1,0,.1,1,1,0,1,1 end
assert(not A.resolveWeatherProfile("next"),"reject cropped title metal")
slice.TopEdge.GetTexCoord=originalCrop
bound("next",full,slice,slice,282,354)
cues.next=0
slice:SetAlpha(0)
assert(cues.next==1 and not A.resolveWeatherProfile("next"),"transparent window keeps secure rows clear")
slice:SetAlpha(1)
bound("next",full,slice,slice,282,354)
slice.TopEdge:SetAtlas("Unknown")
assert(not A.resolveWeatherProfile("next"),"unexpected metal must stay clear")
slice.TopEdge:SetAtlas("_UI-Frame-Metal-EdgeTop")
A.registerWeatherProfile("next",full,nil)
bound("next",strip,slice,slice.BottomEdge,102,100)
slice.BottomEdge.x=slice.BottomEdge.x+5
assert(not A.resolveWeatherProfile("next"),"moved bottom rail is not the measured template")
slice.BottomEdge.x=slice.BottomEdge.x-5
for _,v in ipairs({"1.9.17","1.9.18","1.9.19"}) do
    ver=v
    bound("next",strip,slice,slice.BottomEdge,102,100)
end
for _,v in ipairs({"1.9.20","2.0"}) do
    ver=v
    assert(not A.resolveWeatherProfile("next"))
end
ver="1.9.7-preview.20261212-153205-488Z"
bound("next",strip,slice,slice.BottomEdge,102,100)
ver="1.9.7-preview.unknown"
assert(not A.resolveWeatherProfile("next"))
ver="1.9.3-hotfix"
bound("next",strip,slice,slice.BottomEdge,102,100)
ver="1.9.1"
bound("next",strip,slice,slice.BottomEdge,102,100)
-- Resize all anchored template pieces around the same window centre, as when
-- dragging the stock bottom-right grip. The bottom tile stretches by 118.
for _,r in ipairs({window,slice,window.Bg,window.TitleContainer,slice.BottomEdge,slice.TopEdge}) do r.w=r.w+118 end
for _,r in ipairs({window,slice,window.Bg,slice.LeftEdge,slice.RightEdge}) do r.h=r.h+46 end
for _,r in ipairs({slice.TopEdge,slice.TopLeftCorner,slice.TopRightCorner,window.TitleContainer}) do r.y=r.y+23 end
for _,r in ipairs({slice.BottomEdge,slice.BottomLeftCorner,slice.BottomRightCorner}) do r.y=r.y-23 end
for _,r in ipairs({slice.LeftEdge,slice.TopLeftCorner,slice.BottomLeftCorner}) do r.x=r.x-59 end
for _,r in ipairs({slice.RightEdge,slice.TopRightCorner,slice.BottomRightCorner}) do r.x=r.x+59 end
bound("next",strip,slice,slice.BottomEdge,220,100)
C.loadAddon("Skycoat_Palettes")
local _,_,shipped=A.resolveWeatherProfile("next")
local classes={}
for _,row in ipairs(shipped.layers) do classes[row.class]=true end
assert(classes.icewind and classes.ice and classes.icefringe and classes.snow and classes.snowfall and classes.rainfilm)
assert(classes.rain and classes.storm and classes.runoff)
local resized="QuestTargets-Window-Metal-400x400"
add("next",resized,400,400)
bound("next",resized,slice,slice,400,400)
local readCount=reads
C.combat=true
assert(not A.resolveWeatherProfile("next") and reads==readCount,"no protected geometry reads while locked")
C.combat=false
print("Next! metal window profiles, transparent chrome, scale and unsupported layout guards checked")
