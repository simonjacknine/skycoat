local C=dofile("tests/client.lua")
SkycoatDB={effectSetupComplete=true}
local A=C.load()
local api=SkycoatWeatherProfiles
local weak=setmetatable({},{__mode="v"})
local function collect()
    collectgarbage("collect")
    collectgarbage("collect")
end
local function frame()
    return C.native(nil,"Frame",80,100,100,40)
end
local current,frames=frame()
weak[1]=current
local remove=assert(api.RegisterIntegration("Collect",{
    apiVersion=1,
    palettes=function()
        return {cap={width=100,height=40,layers={{class="snow",point="TOP",relativePoint="TOP",
            x=0,y=0,width=100,height=6,phases={"Interface\\AddOns\\Skycoat\\Media\\Cap.tga"}}}}}
    end,
    resolveSurfaces=function(ctx)
        frames=ctx.frames
        return {{id="temporary",preset="cap",getFrame=function()
            frames[current]={seen=true}
            return current
        end}}
    end,
}))
C.run(.5)
assert(A.profileRenderer:isBound("temporary") and frames[current].seen)
current=frame()
weak[2]=current
api.Invalidate("temporary")
C.run(.5)
collect()
assert(not weak[1] and frames[current].seen,"the previous binding retained its host")
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
remove()
current=nil
assert(not A.profileRenderer:isBound("temporary"))
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.5)
collect()
assert(not weak[2] and not next(frames),"a detached panel or its registry retained its host")
print("Unreferenced foreign frames are collectible after replacement and combat teardown.")
