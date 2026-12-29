-- Only physical pixel rounding may loosen the measured player rim.
local height=1080
PixelUtil={GetPixelToUIUnitFactor=function() return 768/height end}
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,false,false)
local owner=PlayerFrame
local container=owner.PlayerFrameContainer
local rim=container.FrameTexture
local function matches() return A.resolveWeatherProfile("player")==container end
assert(matches())
rim.bbfPixelRounded=true
rim.w,rim.h,rim.x=198.25,70.75,owner.x+.2
C.command("test night snow heavy")
C.run(1,60)
assert(not matches() and not A.profileRenderer:isBound("player"),"flags alone cannot activate a skin")
assert(not C.addonQueries.BetterBlizzFrames and not C.addons.Skycoat_BetterBlizzFrames)
C.event("ADDON_LOADED","BetterBlizzFrames")
C.run(.5,60)
assert(matches() and A.profileRenderer:visibleRegionCount("player")>0,"late BBF must wake the rounded player")
assert(C.addonQueries.BetterBlizzFrames==1,"one load check after the sibling starts")
local _,anchor,_,w,h=A.resolveWeatherProfile("player")
assert(anchor==rim and w==198.25 and h==70.75)
rim.bbfPixelRounded=nil
assert(not matches(),"keep strict checks for unmarked rims even with BBF installed")
rim.bbfPixelRounded=true
rim.w,rim.h=198,71
-- Hand-checked displacements in UI units, including a sub-768p pixel factor.
for _,sample in ipairs({{720,1,1.06,1.09},{1080,1,.71,.74},{1440,.75,.71,.74},{2160,1,.35,.38}}) do
    height,owner.scale=sample[1],sample[2]
    rim.x=owner.x+sample[3]
    assert(matches(),"a physical pixel should fit at "..height)
    rim.x=owner.x+sample[4]
    assert(not matches(),"accepted more than a physical pixel at "..height)
end
rim.x=owner.x
rim.w=198.5
assert(not matches(),"width tolerance must use physical pixels too")
rim.w=198.25
local pixel=PixelUtil
PixelUtil=nil
assert(not matches(),"missing pixel API must keep the original limit")
PixelUtil=pixel
container.VehicleFrameTexture.visible=true
assert(not matches(),"rounding cannot bypass vehicle checks")
container.VehicleFrameTexture.visible=false
rim.rotation=.1
assert(not matches(),"transformed player texture")
rim.rotation=nil
owner.w=232.1
assert(not matches(),"tolerance only applies to the rim")
owner.w=232
assert(matches())
-- BBF may snap the art after login. Neither a layout event nor an extra
-- ADDON_LOADED notification is guaranteed when this setting changes.
C,A=dofile("tests/fixtures/bbf_fixture.lua")(true)
container=PlayerFrame.PlayerFrameContainer
rim=container.FrameTexture
local portrait,mask=container.PlayerPortrait,container.PlayerPortraitMask
rim.w=198.25
C.command("test night snow heavy")
C.run(1,60)
assert(not A.profileRenderer:isBound("player"))
rim.bbfPixelRounded=true
rim:SetRoundLayoutToNearestPixel(true)
C.run(.4,60)
assert(A.profileRenderer:isBound("player"),"late pixel snapping was missed")
portrait:SetShown(false)
C.run(.4,60)
assert(not A.profileRenderer:isBound("player"),"hidden BBF portrait still has weather")
portrait:SetShown(true)
C.run(.4,60)
assert(A.profileRenderer:isBound("player"),"restore the standard BBF portrait")
for _,combat in ipairs({false,true}) do
    if combat then C.combat=true; C.event("PLAYER_REGEN_DISABLED") end
    for _,part in ipairs({rim,portrait,mask}) do
        part:SetVertexColor(1,1,1,0)
        C.run(.4,60)
        assert(not A.profileRenderer:isBound("player"),"transparent player art retained weather")
        part:SetVertexColor(1,1,1,1)
        C.run(.4,60)
        assert(A.profileRenderer:isBound("player"))
    end
end
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.4,60)
portrait.w,portrait.h,portrait.x,portrait.y=61,61,portrait.x+.5,portrait.y-.5
mask.w,mask.x=61,mask.x+.5
assert(not matches(),"do not accept the disabled PTR player shape")
portrait.w,portrait.h,portrait.x,portrait.y=60,60,portrait.x-.5,portrait.y+.5
mask.w,mask.x=60,mask.x-.5
portrait.mask=nil
assert(not matches(),"missing player portrait mask")
portrait.mask=mask
portrait.x=portrait.x+4
assert(not matches(),"shifted portrait")
portrait.x=portrait.x-4
assert(matches())
print("Optional player rounding honors physical pixels, scale and the original frame guards.")
