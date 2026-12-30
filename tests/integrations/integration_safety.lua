-- Simulate secure method listeners without modifying any foreign object.
local listeners=setmetatable({},{__mode="k"})
function hooksecurefunc(object,method,listener)
    assert(not listeners[object],"duplicate secure hook")
    listeners[object]=listener
end
local C=dofile("tests/client.lua")
SkycoatDB={effectSetupComplete=true}
local A=C.load()
local api,driver=SkycoatWeatherProfiles,A.profileRenderer
local function fail() error("fixture failure") end
local function frozen()
    local frame=C.native(nil,"Frame",80,100,100,40)
    local proxy={}
    return setmetatable(proxy,{__index=frame,__newindex=function() error("foreign write") end})
end
local host=frozen()
local profile={width=100,height=40,layers={{class="snow",point="TOP",relativePoint="TOP",
    x=0,y=0,width=100,height=6,phases={"Interface\\AddOns\\Skycoat\\Media\\Rim.tga"}}}}
local function spec(key)
    return {apiVersion=1,priority=10,palettes=function() return {rim=profile} end,
        resolveSurfaces=function()
            return {{id=key,preset="rim",getFrame=function() return host end}}
        end}
end
local function status(text)
    C.messages={}
    C.command("status")
    local found=table.concat(C.messages,"\n")
    assert(found:find(text,1,true),found.."\nmissing "..text)
end
local healthy=spec("extra")
healthy.priority=1
local remove=assert(api.RegisterIntegration("Healthy",healthy))
assert(not api.RegisterIntegration("Healthy",healthy))
assert(not api.RegisterIntegration("Unsupported",{apiVersion=2}))
C.run(1)
assert(driver:boundIntegration("extra")=="Healthy" and not next(host))
status("extra · Healthy · rim")
for _,stage in ipairs({"detect","palettes","resolveSurfaces","bindInvalidation"}) do
    local broken=spec("extra")
    broken[stage]=fail
    local id="Fail_"..stage
    local cancel,reason=api.RegisterIntegration(id,broken)
    assert(not cancel and reason:find("fixture failure"))
    status(id.." disabled · "..stage)
    assert(driver:boundIntegration("extra")=="Healthy")
end

-- A restricted anchor must stay idle without probing its geometry.
local secret=spec("extra")
local restricted=C.native(nil,"Frame",80,100,100,40)
function restricted:IsAnchoringSecret() return true end
restricted.GetRect=fail
secret.resolveSurfaces=function()
    return {{id="extra",preset="rim",getFrame=function() return host,restricted end}}
end
local drop=assert(api.RegisterIntegration("Restricted",secret))
C.run(.5)
assert(not driver:isBound("extra"))
status("extra · idle · Restricted · restricted anchor")
drop()
C.run(.5)
assert(driver:boundIntegration("extra")=="Healthy")

-- Losing the owner during resolution must still try the next candidate.
local hits,teardowns=0,0
local getter=spec("extra")
getter.resolveSurfaces=function()
    return {{id="extra",preset="rim",getFrame=function() hits=hits+1; fail() end}}
end
getter.bindInvalidation=function() return function() teardowns=teardowns+1 end end
local cancel=assert(api.RegisterIntegration("Getter",getter))
C.run(.5)
cancel()
api.Invalidate("extra")
C.run(.5)
assert(driver:boundIntegration("extra")=="Healthy" and teardowns==1 and hits==1)
status("Getter disabled · resolve extra")

-- Keep the boundary around preparation too. A foreign host can throw after
-- the first texture was allocated, when the unit panel copies its depth.
local malformed=spec("extra")
malformed.palettes=function() return {rim=setmetatable({},{__index=fail})} end
assert(api.RegisterIntegration("BadPalette",malformed))
C.run(.5)
status("BadPalette disabled · bind extra")
local late=spec("extra")
local brokenHost=C.native(nil,"Frame",80,100,100,40)
brokenHost.GetFrameLevel=fail
late.resolveSurfaces=function()
    return {{id="extra",preset="rim",getFrame=function() return brokenHost end}}
end
late.palettes=function() return {rim={width=100,height=40,layers=profile.layers,unitFace=true}} end
assert(api.RegisterIntegration("Partial",late))
C.run(.5)
status("Partial disabled · bind extra")
assert(driver:boundIntegration("extra")=="Healthy")
for _,panel in ipairs(C.frames) do
    assert(panel.parent~=brokenHost and panel.anchor~=brokenHost)
end

-- The hook dispatch list must survive removal of a throwing listener.
local signal={Update=function() end}
local notices=0
local observer=spec("observed")
observer.bindInvalidation=function(_,watch) watch(signal,{"Update"},fail) end
assert(api.RegisterIntegration("Observer",observer))
local other=spec("watcher")
other.bindInvalidation=function(_,watch)
    watch(signal,{"Update"},function() notices=notices+1 end)
    return fail
end
local stop=assert(api.RegisterIntegration("Watcher",other))
C.run(.5)
listeners[signal]()
listeners[signal]()
C.run(.5)
assert(not A.weatherTargets.observed and notices==2 and driver:isBound("watcher"))
stop()
listeners[signal]()
assert(notices==2)
status("Observer disabled · observer")
status("Watcher disabled · teardown")

-- A visibility failure may retire the panel, but teardown must wait for safety.
local invalidated
local visibility=spec("extra")
visibility.resolveSurfaces=function()
    return {{id="extra",preset="rim",getFrame=function() return host end,visible=function() if C.combat then fail() end; return true end}}
end
visibility.bindInvalidation=function(invalidate)
    invalidated=invalidate
    return function() assert(not C.combat); teardowns=teardowns+1 end
end
assert(api.RegisterIntegration("Visibility",visibility))
C.run(.5)
assert(driver:boundIntegration("extra")=="Visibility")
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
invalidated("extra")
assert(not driver:isBound("extra") and teardowns==1)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.5)
assert(driver:boundIntegration("extra")=="Healthy" and teardowns==2)
status("Visibility disabled · visibility extra")
remove()
C.run(.5)
assert(not A.weatherTargets.extra and not driver:isBound("extra"))

-- Reject ambiguous routing at registration, even when the host is absent.
local badKind=spec("extra")
badKind.kind="genric"
assert(not api.RegisterIntegration("UnknownKind",badKind),"unexpected kind accepted")
local role=spec("extra")
role.resolveSurfaces=function()
    return {{id="extra",role="unit_player",preset="rim",getFrame=function() return host end}}
end
assert(not api.RegisterIntegration("WrongRole",role),"role silently bypassed player settings")
role.resolveSurfaces=function()
    return {{id="player",role="unit_player",preset="rim",getFrame=function() return host end}}
end
local off=assert(api.RegisterIntegration("PlayerRole",role))
off()
for _,stage in ipairs({"primary","alternate"}) do
    local bad=spec("extra")
    bad.kind,bad.package="hero","Skycoat_BadLayout"
    bad.resolveSurfaces=function()
        return {{id="extra",resolve=function()
            local layout=stage=="primary" and {} or "rim"
            return layout,host,host,100,40,nil,profile,nil,stage=="alternate" and {layoutID={}} or nil
        end}}
    end
    local id="Bad_"..stage
    local drop=assert(api.RegisterIntegration(id,bad))
    C.run(.5)
    status(id.." disabled · resolve extra")
    assert(driver:boundIntegration("extra")~=id)
    drop()
end
print("Adapter failures are isolated across lifecycle, layout, observer and visibility callbacks.")
