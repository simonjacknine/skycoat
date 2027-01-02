-- FlareUI uses a secure state driver to show its target. The unit event may
-- arrive *before* that driver, and the portrait API's IsShown signature does
-- not change when an ancestor hides. No explicit Skycoat refresh is allowed.
local spec=dofile("tests/contracts/Skycoat_FlareUI_fixture.lua")
local C,A=spec.open("early",{measureOnly=true,saved={tracker=false,effectSetupComplete=true,
    effekt=3,seed=6257,seedRandom=false,player=true,target=true}})
local driver=A.profileRenderer
local weather=dofile("tests/helpers/weather_visibility.lua")
local metadata=C_AddOns.GetAddOnMetadata
function C_AddOns.GetAddOnMetadata(id,key)
    if id=="FlareUI" and key=="Version" then return "7.4.12" end
    return metadata(id,key)
end
function GetBuildInfo() return "1.60.1","71346","",16001 end
local function child(parent,x,y,w,h)
    local f=C.native(parent,"Frame",x,y,w,h)
    local scripts={}
    function f:HookScript(event,fn)
        assert(not scripts[event],"duplicate hook")
        scripts[event]=fn
    end
    function f:signal(event)
        if scripts[event] then scripts[event](self) end
    end
    return f
end
local function unit(left)
    local x=left and 200 or 650
    local f=C.native(UIParent,"Button",x,400,200,60)
    function f:IsProtected() return true end
    function f:HookScript() error("protected unit") end
    f.Overlay=child(f,x,400,200,60)
    f.Health=child(f,x,407.5,192,37)
    f.Power=child(f,x,381.5,192,15)
    local cx=x+(left and -122.5 or 122.5)
    local ring=child(f,cx,400,80,80)
    f.RingFrame=ring
    ring.Centre=child(ring,cx,400,80,80)
    ring.Icons=child(ring,x,400,200,60)
    ring.Boss=C.native(ring.Icons,"Texture",cx,400,100,100)
    ring.Boss.visible=false
    f.Portrait=child(f,cx,400,66,66)
    return f
end
local units={player=unit(true),target=unit(false)}
local target=units.target
FlareUI={db={profile={}},UnitFrames={}}
FlareUI_UnitFramesAPI={version=1,GetFrame=function(_,key) return units[key] end,
    GetPortrait=function(_,key) return units[key].Portrait,true end}
local function settle() C.run(.45,20) end
local function stateDriver(shown)
    target.visible=shown
    assert(target.Portrait:IsShown(),"portrait API signature changed")
    target.Overlay:signal(shown and "OnShow" or "OnHide")
    settle()
end
local function retarget()
    C.event("PLAYER_TARGET_CHANGED")
    settle()
end
-- A first-ever target may only appear after combat starts.
target.visible=false
C.event("PLAYER_ENTERING_WORLD",false,false)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(10,20)
assert(not driver:isBound("target") and driver:visibleRegionCount("target")==0)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
retarget()
stateDriver(true)
assert(weather.visible(A,"target","snow"),"first target not prepared during hidden startup")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
settle()
for _,key in ipairs({"player","target"}) do
    local lanes=driver:boundPlayback(key).classes
    local plate=assert(lanes.glaze[2],"missing ice on the bar's exposed flank")
    local texture=plate.texture
    local expected=key=="player" and [[PlayerFrame\Surface\I05]] or [[Target\PortraitOnC60\I05]]
    assert(plate.shown and texture.alpha>0 and texture.sourcePath:find(expected,1,true),key.." wrong ice plate")
    local edge=texture.x+(key=="player" and 6.5 or 34.7)
    assert(math.abs(edge-(key=="player" and 200 or 0))<=2,key.." detached ice plate")
    local arc=lanes.snowslide[1].texture
    assert(arc.w>50 and arc.h>78 and arc.w<80,key.." undersized or distorted portrait slide")
end
for i=1,2 do
    stateDriver(false)
    retarget()
    assert(not driver:isBound("target") and driver:visibleRegionCount("target")==0)
    retarget()
    stateDriver(true)
    assert(weather.visible(A,"target","snow"),"late target OnShow lost the weather")
end

-- Keep the measured panel while out of sight. Same-rank reacquisition in
-- combat must not rely on any geometry access or another layout event.
stateDriver(false)
retarget()
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local rect=target.GetRect
function target:GetRect() error("target was measured in combat") end
retarget()
stateDriver(true)
assert(weather.visible(A,"target","snow"),"prepared target failed to resume")
target.RingFrame.Boss.atlas="UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold"
target.RingFrame.Boss.visible=true
retarget()
assert(not driver:isBound("target"),"normal effects over elite art")
target.GetRect=rect
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
settle()
assert(driver:boundLayout("target")=="FlareUI-Unit-Ring-Elite")
target.RingFrame.Boss.visible=false
retarget()
assert(driver:boundLayout("target")=="FlareUI-Unit-Ring-Normal")

target.w,target.Overlay.w=260,260
target.Overlay:signal("OnSizeChanged")
settle()
assert(driver:boundPlayback("target").profile.width==260,"stale target after resize")
-- A parked unit with unreadable or unknown art must not expose a stale
-- panel. Losing the host entirely permits ordinary native delegation.
stateDriver(false)
target.RingFrame.Centre.forbidden=true
retarget()
assert(not driver:boundIntegration("target"),"prepared a restricted portrait")
target.RingFrame.Centre.forbidden=false
target.RingFrame.Boss.visible=true
target.RingFrame.Boss.atlas="Unknown"
retarget()
assert(not driver:boundIntegration("target"),"prepared an unknown decoration")
target.RingFrame.Boss.visible=false
units.target=nil
retarget()
assert(not driver:boundIntegration("target"),"retained an absent target")
units.target=target
stateDriver(true)
weather.check(C,A,{target="full",player="full"})
-- UnitFramesAPI v1 stores the owner before refreshing ring levels. Even
-- a failure in that refresh must relinquish the owner and permit a retry.
local owners,fail={},true
FlareUI_UnitFramesAPI={
    version=1,GetFrame=FlareUI_UnitFramesAPI.GetFrame,GetPortrait=FlareUI_UnitFramesAPI.GetPortrait,
    RegisterCallback=function(_,owner,callback)
        owners[owner]=callback
        if fail then error("ring level refresh failed") end
    end,
    UnregisterCallback=function(_,owner) owners[owner]=nil end,
}
C.event("PLAYER_ENTERING_WORLD",false,false)
settle()
assert(SkycoatWeatherProfiles.GetIntegrationState("FlareUI")=="FAILED")
assert(not next(owners),"failed subscription retained a portrait callback")
fail=false
C.event("PLAYER_ENTERING_WORLD",false,false)
settle()
assert(next(owners) and driver:boundIntegration("target")=="FlareUI")
SlashCmdList.SKYCOATFLARE("stop")
settle()
assert(not next(owners),"stop retained a portrait callback")
stateDriver(false)
stateDriver(true)
assert(not driver:boundIntegration("target"))
