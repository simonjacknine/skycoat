-- BBF Forever 2.2.5, bigDebuffs.lua, CreateHost. The portrait moves to
-- a layer behind the rim. Its original mask and points stay in place.
local C,A,t,layout=dofile("tests/fixtures/bbf_fixture.lua")(true)
local p=PlayerFrame.PlayerFrameContainer
local driver=A.profileRenderer
p.FrameTexture.bbfPixelRounded=true
function p.PlayerPortrait:SetParent(parent) self.parent=parent end
function t.Portrait:SetParent(parent) self.parent=parent end
layout("sheet")
C.run(1,60)
local function active(key)
    return driver:isBound(key) and driver:visibleRegionCount(key)>0
end
assert(driver:isBound("player") and driver:isBound("target"),"expected both frames before BBF creates its hosts")

local function attach(owner,portrait)
    local container=portrait:GetParent()
    local layer=C.native(container,"Frame",container.x,container.y,232,100)
    function layer:SetShown(value) self.visible=value end
    function layer:SetAlpha(value) self.alpha=value end
    function layer:SetScale(value) self.scale=value end
    portrait:SetParent(layer)
    owner.bbfBigDebuff=C.native(layer,"Frame",portrait.x,portrait.y,60,60)
    return layer
end
local playerLayer=attach(PlayerFrame,p.PlayerPortrait)
local targetLayer=attach(TargetFrame,t.Portrait)
C.run(.5,60)
-- Clear weather still reports both frames as active.
C.command("status")
local status=table.concat(C.messages,"\n")
assert(status:find("Player Frame active",1,true) and status:find("Target Frame active",1,true),status)
C.command("test night snow heavy")
C.run(1,60)
assert(active("player") and active("target"),
    ("Big Debuffs lost weather: player=%s, target=%s"):format(tostring(active("player")),tostring(active("target"))))
assert(driver:boundLayout("target")=="BetterBlizzFrames-Target-PlayerPortrait")
assert(select(2,A.resolveWeatherProfile("player"))==p.FrameTexture)
assert(select(2,A.resolveWeatherProfile("target"))==t.FrameTexture)

-- A lookalike layer cannot authorize a different parent or mask.
for _,case in ipairs({{"player",PlayerFrame,playerLayer,p.PlayerPortraitMask},
                      {"target",TargetFrame,targetLayer,t.PortraitMask}}) do
    local key,owner,layer,mask=unpack(case)
    local function reject(object,field,value)
        local previous=object[field]
        object[field]=value
        assert(not A.resolveWeatherProfile(key),"accepted invalid "..key.." "..field)
        object[field]=previous
        assert(A.resolveWeatherProfile(key))
    end
    reject(owner,"bbfBigDebuff",nil)
    reject(owner.bbfBigDebuff,"parent",layer.parent)
    reject(layer,"parent",UIParent)
    reject(layer,"x",layer.x+5)
    reject(layer,"w",228)
    reject(layer,"scale",.8)
    reject(mask,"parent",layer)
    layer:SetAlpha(0)
    C.run(.4,60)
    assert(not driver:isBound(key))
    layer:SetAlpha(1)
    C.run(.4,60)
    assert(active(key),key.." did not wake when the portrait layer became visible")
end

-- The original target layout can use the same host after a style change.
C.command("test day rain heavy")
layout("stock")
C.event("PLAYER_TARGET_CHANGED")
C.run(.5,60)
assert(active("player") and active("target"))
assert(driver:boundLayout("target")=="UI-HUD-UnitFrame-Target-PortraitOn-C60")
layout("sheet")
TargetFrame:SetShown(false)
C.unitTargetExists=false
C.event("PLAYER_TARGET_CHANGED")
C.run(.5,60)
assert(not driver:isBound("target"))
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local function noMeasure() error("measured a BBF layer during combat") end
playerLayer.GetRect,targetLayer.GetRect=noMeasure,noMeasure
C.unitTargetExists=true
TargetFrame:SetShown(true)
C.event("PLAYER_TARGET_CHANGED")
C.run(.5,60)
assert(active("target"),"prepare the hidden target with its Big Debuffs layer")
for key,layer in pairs({player=playerLayer,target=targetLayer}) do
    layer:SetShown(false)
    assert(not driver:isBound(key))
    layer:SetShown(true)
    assert(driver:isBound(key))
end
print("Big Debuffs keeps weather on both original rims through late setup, target changes and combat.")
