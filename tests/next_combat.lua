local C=dofile("tests/client.lua")
dofile("tests/native_flight_fixture.lua")()
function IsAddOnLoaded(name) return name=="QuestTargets" end
C_AddOns={GetAddOnMetadata=function() return "1.9.17" end}
local hooks,reads=0,0
function hooksecurefunc(obj,name,hook)
    if type(obj)=="string" then obj,name,hook=_G,obj,name end
    if obj.IsProtected and obj:IsProtected() then hooks=hooks+1 end
    local original=obj[name]
    obj[name]=function(...)
        local result={original(...)}
        hook(...)
        return unpack(result)
    end
end
local function compass(x,prev,protected)
    local button=C.native(UIParent,"Button",x,300,60,60)
    button.strata,button.inBar,button.barGap,button.barEdge="MEDIUM",true,10,"RIGHT"
    function button:IsProtected() return protected end
    function button:GetNumPoints() return 1 end
    function button:GetPoint() return "LEFT",prev,"RIGHT",10,0 end
    function button:SetAlpha(a) self.alpha=a end
    local function face(id)
        local art=C.native(button,"Texture",x,300,60,60)
        function art:GetRotation() return 0 end
        function art:GetNumMaskTextures() return 0 end
        function art:GetVertexOffset() return 0,0 end
        function art:GetTextureFilePath() return "Interface\\AddOns\\QuestTargets\\Textures\\QuestCompass"..id end
        function art:GetTexCoord()
            local l,r,t,b=-.5/256,255.5/256,-6.5/256,249.5/256
            return l,t,l,b,r,t,r,b
        end
        local rect=art.GetRect
        function art:GetRect() reads=reads+1; return rect(self) end
        return art
    end
    local up,down=face("Up"),face("Down")
    function button:GetNormalTexture() return up end
    function button:GetPushedTexture() return down end
    return button
end
QuestTargetsMaster=compass(600)
QuestTargetsMaster.barWidth,QuestTargetsMaster.barHeight=200,60
QuestTargetsItemTree=compass(670,QuestTargetsMaster,true)
QuestTargetsMyTargets=compass(740,QuestTargetsItemTree)
SkycoatDB={effectSetupComplete=true}
local A=C.load()
C.loadAddon("Skycoat_Palettes")
C.command("test night snow heavy")
C.run(40,30)
local driver=A.profileRenderer
assert(driver:visibleRegionCount("nextbar")>0)
local before=reads
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
QuestTargetsMyTargets:SetAlpha(0)
assert(not driver:isBound("nextbar"),"hidden sibling retained the entire group")
QuestTargetsMyTargets:SetAlpha(1)
assert(driver:isBound("nextbar"))
QuestTargetsItemTree:SetAlpha(0)
C.run(.3,60)
assert(not driver:isBound("nextbar"))
QuestTargetsItemTree:SetAlpha(1)
C.run(.3,60)
assert(driver:visibleRegionCount("nextbar")>0)
assert(reads==before and hooks==0,"protected buttons must not be wrapped or measured in combat")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.3,60)
QuestTargetsItemTree:SetAlpha(0)
C.run(.3,60)
assert(not driver:isBound("nextbar"))
QuestTargetsItemTree:SetAlpha(1)
C.run(.3,60)
assert(driver:isBound("nextbar"),"an unsignalled return to the prepared group must resume weather")
print("Next! follows protected and ordinary sibling visibility without measuring the bar.")
