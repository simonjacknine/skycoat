-- Each (add-on, load order) gets its own client and Lua globals.
local file,order=...
local spec=dofile(file)
assert(spec.package and (spec.integration or spec.profileOnly),"missing contract identity")
local key=spec.key
local saved={effectSetupComplete=true,effekt=3,seed=3007,seedRandom=false,
    player=false,target=false,minimap=false,tracker=false,xp=false,chat=false,actionbar=false}
saved[key]=true

-- Do not automatically complete a cold load. A callback already handed to
-- C_Timer.After must drain once without reviving an obsolete binding.
local materials,pending,guard={cold={}}
C_Timer={After=function(interval,callback)
    assert(not pending and interval>0,"overlapping texture timers")
    pending=callback
end}
local function poll(retry)
    local callback=assert(pending,"expected a pending texture read")
    pending=nil
    callback()
    if retry then assert(pending,"cold load stopped retrying before completion")
    else assert(not pending,"texture timer rescheduled after cleanup") end
end
local C,A,groups,context=spec.open(order,{
    saved=saved,materials=materials,
    beforeLoad=function(client) guard=dofile("tests/helpers/foreign_frames.lua")(client) end,
})
local api,driver=SkycoatWeatherProfiles,A.profileRenderer
local function settle()
    C.run(.6,60)
    guard.verify()
end
local function active(alternate)
    settle()
    assert(C.addons[spec.package] and driver:isBound(key),"missing integration or binding")
    assert(driver:boundIntegration(key)==spec.integration,"wrong integration owns the subject")
    assert(driver:visibleRegionCount(key)>0,"no active weather on the subject")
    spec.active(C,driver,alternate,true)
end
local function stopped(previous)
    for _,group in ipairs(groups) do
        assert(not group.playing and not group.paused,"orphaned animation")
        -- A new binding can install its own callbacks before the pixels load.
        if group.scripts.OnLoop then
            assert(previous and previous[group]~=group.scripts.OnLoop,"orphaned animation callback")
        end
    end
end
local function idle()
    settle()
    assert(not driver:isBound(key) and not driver:hasSubscribers(),"surface remained active")
    assert(driver:visibleRegionCount()==0 and not pending,"orphaned playback or timer")
    for _,frame in ipairs(C.frames) do
        if not frame.setup and frame~=C.minimapButton then
            for _,texture in ipairs(frame.textures) do
                assert(not texture.shown,"orphaned texture: "..tostring(texture.path))
            end
        end
    end
    stopped()
end

C.command("test night snow heavy")
C.command("temperature cold")
settle()
if order~="early" then
    -- An embedded adapter or a shared sibling can load before its host.
    assert(driver:isBound(key) and not driver:boundIntegration(key),"expected native startup")
    if spec.package~="Skycoat" and not spec.shared then
        assert(not C.addons[spec.package],"standalone package loaded without its host")
    end
    assert(driver:visibleRegionCount(key)>0,"native weather unavailable before integration")
    spec.absent(C,driver)
    if order=="absent" then
        C.command("aus")
        idle()
        return true
    end
    assert(order=="late")
    spec.load(C,guard,context)
    guard.checkpoint()
end
active()

-- Invalidation is a request. Only the next safe pass may inspect geometry.
local function lockdown(change)
    C.combat=true
    C.event("PLAYER_REGEN_DISABLED")
    local calls=C.observeProfiles(A)
    change()
    settle()
    assert(calls.resolutions==0,"resolved a protected layout during combat")
    C.combat=false
    C.event("PLAYER_REGEN_ENABLED")
    settle()
    calls.stop()
    assert(calls.resolutions==1,"combat invalidations did not drain exactly once")
end
-- Exercise the host's own hooks separately so a public invalidation
-- cannot mask a broken observer.
lockdown(function()
    spec.switch(C,guard,context,true)
    spec.switch(C,guard,context,false)
end)
lockdown(function()
    for i=1,30 do api.Invalidate(key) end
end)
active()

-- Put a faulty candidate ahead of the real subject on the same route.
-- A nil frame must fall through. An exception must retire only the probe.
local invalid,reason=api.RegisterIntegration("MissingGetter",{
    apiVersion=1,resolveSurfaces=function() return {{id=key,preset="probe"}} end,
})
assert(not invalid and reason:find("getFrame",1,true),"malformed surface accepted")
local hits,teardowns,broken=0,0,false
local remove=assert(api.RegisterIntegration("ContractProbe",{
    apiVersion=1,priority=5000,
    resolveSurfaces=function()
        return {{id=key,preset="probe",getFrame=function()
            hits=hits+1
            if broken then error("injected getter failure") end
            return nil
        end}}
    end,
    bindInvalidation=function() return function() teardowns=teardowns+1 end end,
}))
active()
assert(hits==1 and teardowns==0,"nil frame did not yield to the existing owner")
broken=true
api.Invalidate(key)
active()
assert(hits==2 and teardowns==1,"getter failure was not isolated")
C.command("status")
assert(table.concat(C.messages,"\n"):find("ContractProbe disabled · resolve "..key,1,true))
api.Invalidate(key)
active()
remove()
remove()
assert(hits==2 and teardowns==1,"retired probe ran again")

dofile("tests/helpers/integration_budget.lua")(C,A,key)
active()

-- Switch with outstanding reads, then repeat while disabling the module.
local function stage(alternate)
    local previous={}
    for _,group in ipairs(groups) do previous[group]=group.scripts.OnLoop end
    materials.cold=setmetatable({},{__index=function() return true end})
    spec.switch(C,guard,context,alternate)
    api.Invalidate(key)
    settle()
    spec.active(C,driver,alternate)
    assert(pending,"rebind did not stage any cold textures")
    assert(driver:visibleRegionCount()==0,"old layers survived a cold rebind")
    stopped(previous)
end
stage(true)
materials.cold={}
poll()
active(true)
stage(false)
poll(true)
C.command("modul "..key.." aus")
settle()
poll()
materials.cold={}
idle()
C.command("modul "..key.." an")
active()
spec.remove(C)
spec.remove(C)
idle()
return true
