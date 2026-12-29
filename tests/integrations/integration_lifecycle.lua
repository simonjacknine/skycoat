-- Use real login, layout and combat events with no separate palette addon.
local loaded={EarlyUI=true}
C_AddOns={IsAddOnLoaded=function(name) return loaded[name] or false end}
local C=dofile("tests/client.lua")
SkycoatDB={effectSetupComplete=true}
local A=C.loadAddon("Skycoat")
local api=SkycoatWeatherProfiles
local function register(id,priority,addon)
    local host=C.native(UIParent,"Frame",320,700,140,36)
    local owner={resolved=0,reads=0,bindings=0,teardowns=0}
    owner.remove=assert(api.RegisterIntegration(id,{
        apiVersion=1,priority=priority,addon=addon,
        palettes=function()
            return {rim={width=140,height=36,layers={{class="snow",point="TOP",relativePoint="TOP",
                x=0,y=0,width=140,height=6,phases={"Interface\\AddOns\\Skycoat\\Media\\Rim.tga"}}}}}
        end,
        resolveSurfaces=function()
            owner.resolved=owner.resolved+1
            return {{id="player",preset="rim",getFrame=function()
                owner.reads=owner.reads+1
                return host,host
            end}}
        end,
        bindInvalidation=function(invalidate)
            owner.bindings=owner.bindings+1
            owner.invalidate=invalidate
            return function() owner.teardowns=owner.teardowns+1 end
        end,
    }))
    return owner
end
local early=register("Early",1,"EarlyUI")
local late=register("Late",10,"LateUI")
local canceled=register("Canceled",50,"MissingUI")
canceled.remove()
local loggedIn,attempts,declared=false,0,0
local release=assert(api.RegisterIntegration("AtLogin",{
    apiVersion=1,
    detect=function() attempts=attempts+1; return loggedIn end,
    resolveSurfaces=function()
        declared=declared+1
        return {{id="login",preset="pending",getFrame=function() end}}
    end,
}))
assert(attempts==1 and declared==0)
loggedIn=true
C.event("PLAYER_LOGIN")
assert(attempts==2 and declared==1)
release()
C.event("PLAYER_ENTERING_WORLD",true,false)
C.event("LOADING_SCREEN_DISABLED")
C.run(1)
assert(A.profileRenderer:isBound("player") and early.reads>0)
assert(early.resolved==1 and early.bindings==1)
assert(late.resolved==0 and late.reads==0 and late.bindings==0)
loaded.MissingUI,loaded.LateUI=true,true
C.event("ADDON_LOADED","MissingUI")
C.event("ADDON_LOADED","LateUI")
C.event("ADDON_LOADED","LateUI")
C.run(1)
assert(canceled.resolved==0 and canceled.bindings==0 and canceled.reads==0)
assert(late.resolved==1 and late.bindings==1 and late.reads>0)

-- Only one safe binding pass may read the host per burst.
local function burst(owner)
    for i=1,30 do owner.invalidate("player") end
end
local before=late.reads
burst(late)
assert(late.reads==before,"invalidation read a frame synchronously")
C.run(1,60)
assert(late.reads==before+1 and late.resolved==1,"repeated layout work for one burst")

local function combat(active)
    C.combat=active
    C.event(active and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
combat(true)
before=late.reads
burst(late)
C.run(1,60)
assert(late.reads==before,"the adapter resolved a protected frame in combat")
combat(false)
C.run(1,60)
assert(late.reads==before+1,"combat invalidations must drain exactly once")

combat(true)
local during=register("During",20)
C.run(1)
assert(during.resolved==0 and during.reads==0,"registration resolved a surface in combat")
combat(false)
C.run(1)
assert(during.resolved==1 and during.bindings==1 and during.reads==1)
local stale=during.invalidate
during.remove()
during.remove()
C.run(1)
assert(during.teardowns==1 and A.profileRenderer:isBound("player"))
before=late.reads
stale("player")
C.run(1)
assert(late.reads==before and during.reads==1,"retired hooks woke the replacement owner")
C.command("simulation 0")
C.command("speed 0")
C.run(.5)
before=late.reads
C.run(.5,30)
C.run(.5,144)
assert(late.reads==before,"steady playback probed the adapter")
burst(late)
C.run(.5,144)
assert(late.reads==before+1,"paused weather must still process layout changes")
late.remove()
early.remove()
C.run(1)
assert(late.teardowns==1 and early.teardowns==1 and not A.profileRenderer:isBound("player"))
-- A delayed adapter already has its cancellation handle when callbacks run.
-- A teardown returned by a self-cancelling binding must still run once.
local retired,teardowns=nil,0
retired=assert(api.RegisterIntegration("Transient",{
    apiVersion=1,addon="TransientUI",
    resolveSurfaces=function()
        return {{id="player",preset="rim",getFrame=function() error("retired") end}}
    end,
    bindInvalidation=function()
        retired()
        return function() teardowns=teardowns+1 end
    end,
}))
C.event("ADDON_LOADED","TransientUI")
retired()
assert(teardowns==1 and not A.profileRenderer:isBound("player"))
print("Login, late activation, invalidation batching, combat deferral and teardown passed.")
