local C=dofile("tests/client.lua")
local units=dofile("tests/unit_fixture.lua")(C)
local owner=units.player
local container=owner.PlayerFrameContainer
local art=container.FrameTexture
local layout="UI-HUD-UnitFrame-Player-PortraitOn"
local metadata={width=198,height=71}
local atlasInfo=C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo=function(name)
    if name:lower()==layout:lower() then return metadata end
    return atlasInfo(name)
end
local profile={width=198,height=71,layers={{class="snow",point="TOP",relativePoint="TOP",
    x=4,y=1,width=32,height=8,phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"}}}}
SkycoatDB={minimap=false,tracker=false,player=true,target=false,actionbar=false,xp=false,next=false,nextbar=false}

-- Only client hooks are simulated. The packaged driver and registry perform
-- every resolution, invalidation and bind.
local scans=0
local function scripts(region)
    local hooks={}
    function region:HasScript(event)
        return event=="OnShow" or event=="OnHide" or event=="OnSizeChanged"
    end
    function region:HookScript(event,handler)
        assert(self:HasScript(event) and not hooks[event],"unexpected or duplicate stock hook")
        hooks[event]=handler
    end
    function region:fire(event)
        if hooks[event] then hooks[event](self) end
    end
end
for _,region in ipairs({owner,container,art,container.AlternatePowerFrameTexture,
    container.VehicleFrameTexture,container.FrameFlash}) do
    scripts(region)
    region.GetChildren=function() scans=scans+1; error("prepared player enumerated children") end
    region.GetRegions=region.GetChildren
end
function art:SetAtlas(value) self.atlas=value end
function art:SetAlpha(value) self.alpha=value end
-- Forever's SimpleRegion exposes GetAlpha. GetEffectiveAlpha is a frame API.
art.GetEffectiveAlpha=false
function art:GetNumMaskTextures() return self.mask and 1 or 0 end
function art:AddMaskTexture(mask) self.mask=mask end
function art:RemoveMaskTexture() self.mask=nil end
function owner:SetPoint(_,_,_,x,y) units.move("player",x,y) end
function container:SetScale(value) self.scale=owner:GetEffectiveScale()*value end
function container:SetParent(value) self.parent=value end
function hooksecurefunc(object,method,handler)
    local original=object[method]
    object[method]=function(...) original(...); handler(...) end
end

local A=C.load()
assert(A.weatherTargets.player,"the packaged stock player must own the prepared path")
C.command("test night snow heavy")
C.run(.25,60)
local function inactive()
    assert(not A.profileRenderer:isBound("player") and A.runtime.edges==nil,
        "unmatched player art must release playback and the procedural edge")
end
inactive()
SkycoatWeatherProfiles.RegisterProfile("player",layout,profile)
local function stock()
    local parent,anchor,prepared,width,height=A.resolveWeatherProfile("player")
    assert(parent==container and anchor==art and prepared==profile and width==198 and height==71,
        "the stock portrait-on profile must bind to its named 198 x 71 artwork")
end
stock()
C.run(3,60)
assert(A.profileRenderer:isBound("player"))
local paint
for _,frame in ipairs(C.frames) do
    if frame.parent==container and frame.anchor==art and frame.textures[1] then paint=frame.textures[1] end
end
assert(paint and paint.shown and paint.w==32 and paint.x==4)
local reads=0
local getRect=art.GetRect
art.GetRect=function(self) reads=reads+1; return getRect(self) end
for i=1,20 do
    owner:SetPoint("CENTER",UIParent,"BOTTOMLEFT",50+i,510)
    art:SetAlpha(.4+i/100)
    C.advance(.05)
end
assert(reads==0 and scans==0,"movement, visible fades and playback must not re-read layout")
art:SetAlpha(0)
C.run(.20,60)
inactive()
art:SetAlpha(1)
C.run(.20,60)
assert(paint.shown)
art.GetAlpha=function() error("restricted alpha") end
art:SetAlpha(.5)
C.run(.20,60)
inactive()
art.GetAlpha=nil
art:SetAlpha(1)
C.run(.20,60)
assert(paint.shown)
units.scale("player",.75)
C.layout("UI_SCALE_CHANGED")
stock()
assert(paint.owner:GetEffectiveScale()==.75 and paint.w==32 and paint.x==4,
    "relative movement and inherited scale must apply once")

local secret={}
issecretvalue=function(value) return rawequal(value,secret) end
local function reject(object,field,value)
    local old=object[field]
    object[field]=value
    assert(not A.resolveWeatherProfile("player"),"accepted invalid player "..field)
    object[field]=old
    stock()
end
reject(owner,"unit","vehicle")
reject(owner,"unit",secret)
reject(owner,"w",240)
reject(container,"parent",UIParent)
reject(container,"w",210)
reject(container,"VehicleFrameTexture",nil)
reject(container.VehicleFrameTexture,"visible",true)
reject(container.VehicleFrameTexture,"IsShown",function() return secret end)
reject(container.AlternatePowerFrameTexture,"visible",true)
container.FrameFlash.visible=true
stock()
container.FrameFlash.visible=false
reject(art,"atlas","plunderstorm-ui-hud-unitframe-player-portraiton")
reject(art,"atlas","UnitFrameReplacement")
reject(art,"parent",owner)
reject(art,"x",art.x+4)
reject(art,"w",197)
reject(art,"scale",.8)
reject(art,"uv",{1,0,1,1,0,0,0,1})
reject(art,"GetTexCoord",false)
reject(art,"rotation",math.pi)
reject(art,"forbidden",true)
reject(art,"GetAtlas",function() return secret end)
reject(art,"alpha",0)
reject(owner,"visible",false)
reject(metadata,"width",205)

container:SetScale(1.2)
C.run(.20,60)
inactive()
container:SetScale(1)
C.run(.20,60)
assert(paint.shown)
container:SetParent(UIParent)
C.run(.20,60)
inactive()
container:SetParent(owner)
C.run(.20,60)
assert(paint.shown)
local mask=container.PlayerPortraitMask
art:AddMaskTexture(mask)
C.run(.20,60)
inactive()
art:RemoveMaskTexture(mask)
C.run(.20,60)
assert(paint.shown)

for _,case in ipairs({{art,"visible",false,"OnHide","OnShow"},
    {container.AlternatePowerFrameTexture,"visible",true,"OnShow","OnHide"},
    {owner,"w",240,"OnSizeChanged","OnSizeChanged"}}) do
    local region,field,value,changed,restored=unpack(case)
    local old=region[field]
    region[field]=value
    region:fire(changed)
    C.run(.20,60)
    inactive()
    assert(not paint.shown)
    region[field]=old
    region:fire(restored)
    C.run(.20,60)
    assert(paint.shown and A.profileRenderer:isBound("player"))
end
art:SetAtlas("plunderstorm-ui-hud-unitframe-player-portraiton")
C.run(.20,60)
inactive()
art:SetAtlas(layout)
C.run(.20,60)
assert(paint.shown)

local previous=art
art=C.native(container,"Texture",owner.x,owner.y,198,71,layout)
art.GetTexCoord,art.GetRotation=previous.GetTexCoord,previous.GetRotation
scripts(art)
container.FrameTexture=art
container:fire("OnSizeChanged")
C.run(.20,60)
stock()
assert(paint.owner.anchor==art,"a new stock texture must replace the old playback anchor")
local signals=0
local changed=A.weatherProfileChanged
A.weatherProfileChanged=function(key) signals=signals+1; changed(key) end
previous:fire("OnHide")
assert(signals==0,"a retired texture must not wake player playback")
SkycoatWeatherProfiles.RegisterTarget("player",function() return "OtherSkin",owner,art,198,71 end)
C.run(.20,60)
inactive()
local before=signals
art:fire("OnHide")
assert(signals==before,"a stock hook must sleep while an adapter owns the target")
SkycoatWeatherProfiles.RegisterTarget("player",nil)
C.run(.20,60)
stock()
assert(paint.shown)
SkycoatWeatherProfiles.RegisterProfile("player",layout,nil)
C.run(.20,60)
inactive()
before=signals
art:fire("OnShow")
assert(signals==before,"a missing stock profile needs no native wakeups")
print("Forever player profile validates its named art and follows stock layout changes.")
