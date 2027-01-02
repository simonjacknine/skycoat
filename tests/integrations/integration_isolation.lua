-- An adapter may fit and annotate its inputs. Neither a rejected activation
-- nor a resolver failure may corrupt the original native palette.
local C,A=dofile("tests/fixtures/bbf_fixture.lua")(true)
local api=SkycoatWeatherProfiles
local layout="UI-QuestTracker-Primary-Objective-Header"
local original=assert(A.profileForLayout("tracker",layout))
local first=original.layers[1].phases[1]
local function poison(profile)
    profile.layers[1].phases[1]="broken"
    error("simulated failure")
end
local remove,failure=api.RegisterIntegration("FailedActivation",{
    apiVersion=1,requiresPalettes=true,
    palettes=function(ctx)
        local buttons=ctx.tools.buttonWeather()
        local veil=ctx.tools.chatVeil()
        buttons.horizontal[1].phases[1]="broken"
        veil[1].phases[1]="broken"
        assert(ctx.tools.buttonWeather().horizontal[1].phases[1]~="broken")
        assert(ctx.tools.chatVeil()[1].phases[1]~="broken")
        poison(ctx.tools.rails)
    end,
    resolveSurfaces=function() error("unreachable") end,
})
assert(not remove and failure:find("simulated failure"))
assert(original.layers[1].phases[1]==first,"failed adapter changed native palette tools")
local calls=0
local cancel=assert(api.RegisterIntegration("FailedFit",{
    apiVersion=1,kind="hero",package="Skycoat_FailedFit",
    resolveSurfaces=function()
        return {{id="tracker",resolve=function(key,lookup)
            calls=calls+1
            local source=lookup(layout)
            assert(source==lookup(layout),"input identity must be stable")
            poison(source)
        end}}
    end,
}))
A.resolveWeatherProfile("tracker")
assert(calls==1 and original.layers[1].phases[1]==first,"failed fit changed registered inputs")
cancel()

local rim=PlayerFrame.PlayerFrameContainer.FrameTexture
assert(A.resolveWeatherProfile("player"))
function rim:IsAnchoringSecret() return true end
assert(not A.resolveWeatherProfile("player"),"restricted fitted anchor")
rim.IsAnchoringSecret=nil
assert(A.resolveWeatherProfile("player"))
print("Shared palette isolation and fitted anchor restrictions passed.")
