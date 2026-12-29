-- A fitted Classic panel owns live regions. Switching back to a stock rim
-- must release them without unloading the rest of the BBF integration.
local C,A=dofile("tests/fixtures/bbf_fixture.lua")(true)
local driver=A.profileRenderer
local weak=setmetatable({},{__mode="v"})
local function classic()
    local owner=PlayerFrame
    -- Keep this fake frame out of the fixture's permanent children list.
    local host=C.native(nil,"Frame",owner.x,owner.y,232,100)
    host.parent=owner
    local rim=C.native(host,"Texture",owner.x-19,owner.y-8,232,100)
    owner.ClassicFrame,host.Texture=host,rim
    function rim:GetTexCoord() return 1,0,1,.78125,.09375,0,.09375,.78125 end
    function rim:GetTexture() return "Interface/TargetingFrame/UI-TargetingFrame" end
    function rim:GetVertexOffset() return 0,0 end
    function rim:GetNumMaskTextures() return 0 end
    function rim:SetTexture(file) self.file=file end
    owner.PlayerFrameContainer.FrameTexture.alpha=0
    weak[1]=host
    A.weatherProfileChanged("player")
    C.run(.5,60)
    assert(driver:boundLayout("player")=="BetterBlizzFrames-Player-classic")
    return rim
end
C.command("test night snow heavy")
classic()
PlayerFrame.ClassicFrame=nil
PlayerFrame.PlayerFrameContainer.FrameTexture.alpha=1
A.weatherProfileChanged("player")
C.run(.5,60)
assert(driver:boundLayout("player")=="UI-HUD-UnitFrame-Player-PortraitOn")
collectgarbage("collect")
collectgarbage("collect")
assert(not weak[1],"the cached fit retained its old Classic host")

-- A raw secure hook would bypass both callback isolation and teardown.
local rim=classic()
local calls=0
C.addons.Skycoat_BetterBlizzFrames.bbf.path=function() calls=calls+1; error("unreadable Classic texture") end
rim:SetTexture("bad.png")
C.run(.5,60)
assert(calls==1 and not driver:boundIntegration("player"))
rim:SetTexture("later.png")
assert(calls==1,"a stale assignment hook ran after the integration retired")
print("BBF releases obsolete Classic fits and retires failing assignment observers.")
