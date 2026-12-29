-- Retiring or notifying a losing integration must not disturb a prepared
-- combat panel. A higher ranked candidate can still recover on a later event.
BBF={ClassicFrames=function() end}
local C,A,target=dofile("tests/fixtures/bbf_fixture.lua")(true)
local api,driver=SkycoatWeatherProfiles,A.profileRenderer
local function candidate(id,priority)
    local site={host=C.native(nil,"Frame",300,400,120,40),reads=0,checks=0}
    site.remove=assert(api.RegisterIntegration(id,{
        apiVersion=1,priority=priority,
        palettes=function()
            return {rim={width=120,height=40,layers={{class="snow",point="TOP",relativePoint="TOP",
                x=0,y=0,width=120,height=6,phases={"Interface\\AddOns\\Skycoat\\Media\\Rim.tga"}}}}}
        end,
        resolveSurfaces=function()
            return {{id="target",preset="rim",getFrame=function()
                site.reads=site.reads+1
                return site.host
            end,visible=function()
                site.checks=site.checks+1
                return not site.hidden
            end}}
        end,
        bindInvalidation=function(invalidate) site.refresh=function() invalidate("target") end end,
    }))
    return site
end

C.run(1)
local high=candidate("High",20)
C.run(1)
assert(driver:boundIntegration("target")=="High")
local before=high.reads
local low=candidate("Low",10)
C.run(.5)
for i=1,5 do
    low.refresh()
    BBF.ClassicFrames()
    target.FrameTexture:SetTexture("foreign.png")
    C.advance(.05)
end
assert(high.reads==before,"a lower-ranked observer invalidated the active panel")
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
low.remove()
assert(driver:isBound("target") and driver:boundIntegration("target")=="High")
local checks=high.checks
for i=1,30 do high.refresh() end
assert(high.checks==checks+1 and high.reads==before,"combat bursts repeated validation")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.5)
local fallback=candidate("Fallback",10)
high.host=nil
high.refresh()
C.run(.5)
assert(driver:boundIntegration("target")=="Fallback")
high.host=C.native(nil,"Frame",300,400,120,40)
high.hidden=true
high.refresh()
C.run(.5)
assert(not driver:isBound("target"),"a rejected surface should not inherit the previous panel")
high.hidden=false
high.refresh()
C.run(.5)
assert(driver:boundIntegration("target")=="High")
fallback.remove()
high.remove()
print("Only eligible contenders can invalidate a surface, including during combat.")
